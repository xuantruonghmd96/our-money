using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Core;
using OurMoney.Api.Data;

namespace OurMoney.Api.Sync;

public sealed partial class SyncMutations
{
    private sealed record TransferLink(Guid Source, Guid Destination, Guid? Fee, bool IsNew)
    {
        internal IEnumerable<Guid> Ids => new[] { (Guid?)Source, Destination, Fee }.OfType<Guid>();
    }

    internal async Task<SyncResult[]> ApplyTransactionsAsync(SyncInput[] unit, ILookup<SyncKey, SyncInput> pending,
        DateTime now, CancellationToken ct)
    {
        var requested = unit.ToDictionary(input => input.Key.Id);
        var ids = requested.Keys.ToArray();
        var query = db.Transactions.IgnoreQueryFilters(["Live", "VisibleWallet"]);
        var stored = await query.Where(t => ids.Contains(t.Id) || ids.Contains(t.TransferDestinationId!.Value)
                || ids.Contains(t.TransferFeeId!.Value)).ToDictionaryAsync(t => t.Id, ct);
        var links = stored.Values.Where(t => t.TransferDestinationId.HasValue)
            .Select(t => new TransferLink(t.Id, t.TransferDestinationId!.Value, t.TransferFeeId, false)).ToList();
        foreach (var input in unit.Where(i => !stored.ContainsKey(i.Key.Id)))
        {
            var data = (TransactionData)input.Data!;
            if (data.TransferDestinationId is Guid destination)
                links.Add(new(input.Key.Id, destination, data.TransferFeeId, true));
        }

        var referenced = links.SelectMany(link => link.Ids).ToArray();
        if (referenced.Distinct().Count() != referenced.Length)
            return SyncPushService.Reject(unit, unit[0], "invalid_transfer");
        var missing = referenced.Except(stored.Keys).ToArray();
        if (missing.Length != 0)
        {
            foreach (var row in await query.Where(t => missing.Contains(t.Id)).ToListAsync(ct)) stored.Add(row.Id, row);
        }

        foreach (var link in links.Where(l => l.IsNew))
        {
            if (link.Ids.Any(id => !requested.ContainsKey(id) || stored.ContainsKey(id)))
                return SyncPushService.Reject(unit, requested[link.Source], "invalid_transfer");
        }
        var byMember = links.SelectMany(link => link.Ids.Select(id => (id, link))).ToDictionary(item => item.id, item => item.link);
        var before = stored.Values.ToDictionary(t => t.Id, t => (t.IsDeleted, t.AmountMinor, t.ClientUpdatedAt));
        var transferCategoryKeys = new[] { "expense.sent_money", "income.received_money", "expense.other" };
        var transferCategories = links.Count == 0 ? new Dictionary<string, Guid>() :
            await db.Categories.Where(c => transferCategoryKeys.Contains(c.SystemKey))
                .ToDictionaryAsync(c => c.SystemKey!, c => c.Id, ct);
        var results = new List<SyncResult>(unit.Length);
        var initialCategories = new Dictionary<Guid, Guid>();
        var mergeTypes = new Dictionary<Guid, string?>();
        var mergeTargets = new Dictionary<Guid, CategoryResponse?>();
        foreach (var input in unit)
        {
            var id = input.Key.Id;
            var data = (TransactionData)input.Data!;
            var time = SyncPushService.Timestamp(input, now);
            stored.TryGetValue(id, out var existing);
            byMember.TryGetValue(id, out var link);
            if (existing is not null && time <= existing.ClientUpdatedAt)
            {
                results.Add(input.Result("unchanged"));
                continue;
            }
            if (existing is not null && input.IsDeleted)
            {
                Delete(existing, time);
                existing.LastEditedBy = db.OwnerId;
                results.Add(input.Result("accepted"));
                continue;
            }

            var merged = data.CategoryMergeFromId is not null;
            var initialCategory = data.CategoryMergeFromId ?? data.CategoryId;
            var mergedFromDraft = false;
            if (merged)
            {
                var sourceType = await ReadCategoryTypeAsync(initialCategory);
                if (sourceType is null && existing is null &&
                    pending[new("category", initialCategory)].FirstOrDefault() is
                    { IsDeleted: true, Data: CategoryData { SystemKey: null, DebtDirection: null } draft } &&
                    Valid(new CreateCategoryRequest { Type = draft.Type, Name = draft.Name, Icon = draft.Icon, ParentId = draft.ParentId }))
                {
                    sourceType = draft.Type;
                    mergedFromDraft = true;
                }
                if (!mergeTargets.TryGetValue(data.CategoryId, out var target))
                {
                    target = await categories.GetAsync(data.CategoryId, ct);
                    mergeTargets.Add(data.CategoryId, target);
                }
                if (sourceType is null || target is null ||
                    !CategoryService.CanMerge(initialCategory, sourceType, target) ||
                    target.WalletIds is { } idsForCategory && !idsForCategory.Contains(data.WalletId) ||
                    existing is not null && await ReadCategoryTypeAsync(existing.CategoryId) != sourceType)
                    return SyncPushService.Reject(unit, input, "reference_unavailable");
            }
            initialCategories[id] = initialCategory;

            var linkedSide = link is not null && id != link.Fee;
            var paired = linkedSide && !EndsDeleted(link!.Source) && !EndsDeleted(link.Destination);
            var newTransferDefault = existing is null && linkedSide &&
                initialCategory == transferCategories[id == link!.Source ? "expense.sent_money" : "income.received_money"];
            var automaticTransfer = link?.IsNew == true && (newTransferDefault || id == link.Fee);
            if ((existing is not null && (existing.TransferDestinationId != data.TransferDestinationId ||
                    existing.TransferFeeId != data.TransferFeeId))
                || (data.TransferFeeId is not null && data.TransferDestinationId is null)
                || (paired && existing is not null && (existing.WalletId != data.WalletId || (!merged && existing.CategoryId != data.CategoryId))))
                return SyncPushService.Reject(unit, input, "invalid_transfer");

            var note = data.Note;
            var automaticNote = data.Origin switch
            {
                "openingBalance" => "Opening balance",
                "balanceAdjustment" => "Balance adjustment",
                _ => null
            };
            if (data.Origin is not null)
            {
                if (automaticNote is null || link is not null || data.ReportFlagOverridden
                    || (existing is not null && (existing.Note != automaticNote || existing.WalletId != data.WalletId ||
                        existing.GeneratedNote != data.Origin))
                    || data.EventId is not null || data.ParticipantId is not null
                    || !await db.Categories.AnyAsync(c => c.Id == initialCategory &&
                        (c.SystemKey == "expense.other" || c.SystemKey == "income.other"), ct))
                    return SyncPushService.Reject(unit, input, "invalid_automatic_entry");
                note = automaticNote;
            }

            if (!Valid(new TransactionRequest
            {
                WalletId = data.WalletId,
                CategoryId = data.CategoryId,
                AmountMinor = data.AmountMinor,
                OccurredAt = data.OccurredAt,
                LocalDate = data.LocalDate,
                Note = note
            }))
                return SyncPushService.Reject(unit, input, "invalid_transaction");
            // A batch can include entries made before their references were archived or deleted offline.
            var history = new HistoricalTransactionReferences(
                WasAvailableBeforeChange("wallet", data.WalletId, input.ClientUpdatedAt),
                WasAvailableBeforeChange("event", data.EventId, input.ClientUpdatedAt),
                WasAvailableBeforeChange("participant", data.ParticipantId, input.ClientUpdatedAt));
            var referenceCategory = merged && existing is not null ? existing.CategoryId
                : mergedFromDraft ? data.CategoryId : initialCategory;
            var (allowed, defaultFlag) = await transactions.CheckReferencesAsync(existing is { IsDeleted: false } ? existing : null,
                data.WalletId, referenceCategory, data.EventId, data.ParticipantId,
                automaticNote is not null || automaticTransfer || mergedFromDraft, ct, history);
            if (!allowed) return SyncPushService.Reject(unit, input, "reference_unavailable");

            var row = existing ?? new Transaction
            {
                Id = id,
                OwnerId = db.OwnerId,
                CreatedBy = db.OwnerId,
                LastEditedBy = db.OwnerId,
                ClientUpdatedAt = time,
                WalletId = data.WalletId,
                CategoryId = data.CategoryId,
                AmountMinor = data.AmountMinor,
                OccurredAt = data.OccurredAt,
                LocalDate = data.LocalDate
            };
            row.WalletId = data.WalletId;
            row.CategoryId = data.CategoryId;
            row.AmountMinor = data.AmountMinor;
            row.OccurredAt = data.OccurredAt;
            row.LocalDate = data.LocalDate;
            if (row.Note != note) row.GeneratedNote = null;
            row.Note = note;
            if (automaticNote is not null) row.GeneratedNote = data.Origin;
            if (link?.IsNew == true && data.GeneratedNote is { } kind)
            {
                var expected = id == link.Source ? ("transferTo", "Transfer to ")
                    : id == link.Destination ? ("transferFrom", "Transfer from ")
                    : ("transferFee", "Transfer fee from ");
                if (kind == expected.Item1 && note?.StartsWith(expected.Item2, StringComparison.Ordinal) == true)
                    row.GeneratedNote = kind;
            }
            row.EventId = data.EventId;
            row.ParticipantId = data.ParticipantId;
            row.TransferDestinationId = data.TransferDestinationId;
            row.TransferFeeId = data.TransferFeeId;
            row.ClientUpdatedAt = time;
            row.LastEditedBy = db.OwnerId;
            row.IsDeleted = input.IsDeleted;
            if (merged)
            {
                row.IncludeInReports = data.IncludeInReports;
                row.ReportFlagOverridden = data.ReportFlagOverridden;
            }
            else
            {
                TransactionService.SetReportFlag(row, data.ReportFlagOverridden ? data.IncludeInReports : null,
                    newTransferDefault || automaticNote is not null ? false : defaultFlag);
            }
            if (existing is null)
            {
                stored.Add(row.Id, row);
                db.Transactions.Add(row);
            }
            results.Add(input.Result("accepted"));
        }

        foreach (var link in links)
        {
            if (link.Ids.Any(id => !stored.ContainsKey(id)) || !await ApplyTransferRulesAsync(link, stored, before, initialCategories, transferCategories, ct))
                return SyncPushService.Reject(unit, unit.First(i => link.Ids.Contains(i.Key.Id)), "invalid_transfer");
        }
        await db.SaveChangesAsync(ct);
        return results.ToArray();

        bool EndsDeleted(Guid id)
        {
            var existed = before.TryGetValue(id, out var previous);
            if (requested.TryGetValue(id, out var change) &&
                (!existed || SyncPushService.Timestamp(change, now) > previous.ClientUpdatedAt))
                return change.IsDeleted;
            return existed && previous.IsDeleted;
        }

        async Task<string?> ReadCategoryTypeAsync(Guid categoryId)
        {
            if (!mergeTypes.TryGetValue(categoryId, out var type))
            {
                type = await db.Categories.Where(c => c.Id == categoryId).Select(c => c.Type).SingleOrDefaultAsync(ct);
                mergeTypes.Add(categoryId, type);
            }
            return type;
        }

        bool WasAvailableBeforeChange(string entity, Guid? id, DateTimeOffset time) => id is Guid key
            && pending[new(entity, key)].FirstOrDefault() is { } change
            && (change.IsDeleted || change.Data is WalletData { IsArchived: true })
            && time <= change.ClientUpdatedAt;
    }

    private async Task<bool> ApplyTransferRulesAsync(TransferLink link, Dictionary<Guid, Transaction> stored,
        Dictionary<Guid, (bool IsDeleted, long AmountMinor, DateTime ClientUpdatedAt)> before,
        Dictionary<Guid, Guid> initialCategories, Dictionary<string, Guid> transferCategories, CancellationToken ct)
    {
        var source = stored[link.Source];
        var destination = stored[link.Destination];
        var fee = link.Fee is Guid feeId ? stored[feeId] : null;
        var newPair = link.IsNew || (before[link.Source].IsDeleted || before[link.Destination].IsDeleted)
            && !source.IsDeleted && !destination.IsDeleted;
        var changedAmount = link.IsNew || before[link.Source].AmountMinor != source.AmountMinor ||
            before[link.Destination].AmountMinor != destination.AmountMinor;
        if (newPair || (changedAmount && !source.IsDeleted && !destination.IsDeleted))
        {
            var wallets = await db.Wallets.IgnoreQueryFilters(["Live"]).Where(w => w.Id == source.WalletId || w.Id == destination.WalletId)
                .ToDictionaryAsync(w => w.Id, ct);
            if (wallets.Count != 2) return false;
            var from = wallets[source.WalletId];
            var to = wallets[destination.WalletId];
            if (newPair)
            {
                if ((source.IsDeleted || !destination.IsDeleted) && InitialCategory(source) != transferCategories["expense.sent_money"] ||
                    (destination.IsDeleted || !source.IsDeleted) && InitialCategory(destination) != transferCategories["income.received_money"] ||
                    (link.IsNew && fee is not null && (InitialCategory(fee) != transferCategories["expense.other"] || fee.WalletId != from.Id)))
                    return false;

                if (link.IsNew)
                {
                    SetDefaultNote(source, $"Transfer to {to.Name}", "transferTo");
                    SetDefaultNote(destination, $"Transfer from {from.Name}", "transferFrom");
                    if (fee is not null) SetDefaultNote(fee, $"Transfer fee from {from.Name} to {to.Name}", "transferFee");
                }
            }
            // The first snapshot can already include a one-sided edit.
            var rate = TransferRate.Calculate(from.Currency, source.AmountMinor, to.Currency, destination.AmountMinor);
            if (rate is null) return false;
            source.TransferRate = rate;
            source.LastEditedBy = db.OwnerId;
        }
        if (fee is { IsDeleted: false } && source.IsDeleted && destination.IsDeleted
            && (link.IsNew || !before[link.Source].IsDeleted || !before[link.Destination].IsDeleted))
        {
            var time = source.ClientUpdatedAt > destination.ClientUpdatedAt ? source.ClientUpdatedAt : destination.ClientUpdatedAt;
            Delete(fee, time);
            fee.LastEditedBy = db.OwnerId;
        }
        return true;

        Guid InitialCategory(Transaction row) => initialCategories.GetValueOrDefault(row.Id, row.CategoryId);

        static void SetDefaultNote(Transaction row, string note, string kind)
        {
            if (!string.IsNullOrWhiteSpace(row.Note)) return;
            row.Note = note;
            row.GeneratedNote = kind;
        }
    }
}
