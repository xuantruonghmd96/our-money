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
        var before = stored.Values.ToDictionary(t => t.Id, t => (t.IsDeleted, t.AmountMinor));
        var results = new List<SyncResult>(unit.Length);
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

            var linkedSide = link is not null && id != link.Fee;
            var paired = linkedSide && !link!.IsNew && !before[link.Source].IsDeleted && !before[link.Destination].IsDeleted;
            if ((existing is not null && (existing.TransferDestinationId != data.TransferDestinationId ||
                    existing.TransferFeeId != data.TransferFeeId))
                || (data.TransferFeeId is not null && data.TransferDestinationId is null)
                || (paired && existing is not null && (existing.WalletId != data.WalletId || existing.CategoryId != data.CategoryId)))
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
                if (automaticNote is null || existing is not null || link is not null || data.ReportFlagOverridden
                    || data.EventId is not null || data.ParticipantId is not null
                    || !await db.Categories.AnyAsync(c => c.Id == data.CategoryId &&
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
            var (allowed, defaultFlag) = await transactions.CheckReferencesAsync(existing is { IsDeleted: false } ? existing : null,
                data.WalletId, data.CategoryId, data.EventId, data.ParticipantId, automaticNote is not null || link?.IsNew == true,
                ct, history);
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
            row.Note = note;
            row.EventId = data.EventId;
            row.ParticipantId = data.ParticipantId;
            row.TransferDestinationId = data.TransferDestinationId;
            row.TransferFeeId = data.TransferFeeId;
            row.ClientUpdatedAt = time;
            row.LastEditedBy = db.OwnerId;
            row.IsDeleted = input.IsDeleted;
            TransactionService.SetReportFlag(row, data.ReportFlagOverridden ? data.IncludeInReports : null,
                linkedSide || automaticNote is not null ? false : defaultFlag);
            if (existing is null)
            {
                stored.Add(row.Id, row);
                db.Transactions.Add(row);
            }
            results.Add(input.Result("accepted"));
        }

        foreach (var link in links)
        {
            if (link.Ids.Any(id => !stored.ContainsKey(id)) || !await ApplyTransferRulesAsync(link, stored, before, ct))
                return SyncPushService.Reject(unit, unit.First(i => link.Ids.Contains(i.Key.Id)), "invalid_transfer");
        }
        await db.SaveChangesAsync(ct);
        return results.ToArray();

        bool WasAvailableBeforeChange(string entity, Guid? id, DateTimeOffset time) => id is Guid key
            && pending[new(entity, key)].FirstOrDefault() is { } change
            && (change.IsDeleted || change.Data is WalletData { IsArchived: true })
            && time <= change.ClientUpdatedAt;
    }

    private async Task<bool> ApplyTransferRulesAsync(TransferLink link, Dictionary<Guid, Transaction> stored,
        Dictionary<Guid, (bool IsDeleted, long AmountMinor)> before, CancellationToken ct)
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
                var keys = new[] { "expense.sent_money", "income.received_money", "expense.other" };
                var categoriesByKey = await db.Categories.Where(c => keys.Contains(c.SystemKey))
                    .ToDictionaryAsync(c => c.SystemKey!, c => c.Id, ct);
                if (source.CategoryId != categoriesByKey["expense.sent_money"] ||
                    destination.CategoryId != categoriesByKey["income.received_money"] ||
                    (link.IsNew && fee is not null && (fee.CategoryId != categoriesByKey["expense.other"] || fee.WalletId != from.Id)) ||
                    (link.IsNew && from.Currency == to.Currency && source.AmountMinor != destination.AmountMinor))
                    return false;

                if (link.IsNew)
                {
                    if (string.IsNullOrWhiteSpace(source.Note)) source.Note = $"Transfer to {to.Name}";
                    if (string.IsNullOrWhiteSpace(destination.Note)) destination.Note = $"Transfer from {from.Name}";
                    if (fee is not null && string.IsNullOrWhiteSpace(fee.Note)) fee.Note = $"Transfer fee from {from.Name} to {to.Name}";
                }
            }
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
    }
}
