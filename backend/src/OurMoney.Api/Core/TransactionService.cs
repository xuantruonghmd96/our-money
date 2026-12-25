using System.Data;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record TransactionResponse(Guid Id, Guid WalletId, Guid CategoryId, string Type,
    string Currency, long AmountMinor, DateTime OccurredAt, DateOnly LocalDate, string? Note, bool IncludeInReports,
    string Direction, bool ReportFlagOverridden, Guid? ParticipantId, string? ParticipantName,
    Guid? EventId, string? EventName, Guid? PairedTransactionId,
    [property: JsonNumberHandling(JsonNumberHandling.WriteAsString | JsonNumberHandling.AllowReadingFromString)] decimal? TransferRate);

public sealed record TransactionImpact(int TransactionCount, Guid[] WalletIds, long? PairedAmountMinor,
    Guid? FeeWalletId, long? FeeMinor);
public sealed record ParticipantChoice(Guid Id, string Name);
public sealed record TransactionWrite(TransactionResponse? Item = null, string? InvalidField = null, bool Conflict = false);
internal readonly record struct HistoricalTransactionReferences(bool Wallet, bool Event, bool Participant);

public sealed partial class TransactionService(MoneyDbContext db, TimeProvider clock, CategoryService categories, WalletService wallets)
{
    private IQueryable<TransactionResponse> Details(IQueryable<Transaction> transactions) =>
        transactions.Select(t => new TransactionResponse(t.Id, t.WalletId, t.CategoryId, t.Category.Type,
            t.Wallet.Currency, t.AmountMinor, t.OccurredAt, t.LocalDate, t.Note, t.IncludeInReports,
            t.Category.DebtDirection ?? (t.Category.Type == "income" ? "inflow" : "outflow"),
            t.ReportFlagOverridden, t.ParticipantId,
            db.Participants.Where(p => p.Id == t.ParticipantId).Select(p => p.Name).SingleOrDefault(),
            t.EventId, db.Events.Where(e => e.Id == t.EventId).Select(e => e.Name).SingleOrDefault(),
            db.Transactions.Where(p => p.Id == t.TransferDestinationId || p.TransferDestinationId == t.Id)
                .Select(p => (Guid?)p.Id).SingleOrDefault(), t.TransferRate));

    public Task<List<ParticipantChoice>> ParticipantsAsync(CancellationToken ct) =>
        db.Participants.OrderByDescending(p => p.Id).Select(p => new ParticipantChoice(p.Id, p.Name)).ToListAsync(ct);

    public async Task<List<TransactionResponse>?> ListAsync(TransactionListQuery query, CancellationToken ct)
    {
        if (query.WalletId is Guid walletId && !await db.Wallets.AnyAsync(w => w.Id == walletId, ct))
            return null;

        var transactions = db.Transactions.ForWallets(query.WalletId, query.RespectWalletExclusions).InPeriod(query)
            .OrderByDescending(t => t.LocalDate).ThenByDescending(t => t.OccurredAt).ThenByDescending(t => t.Id);
        return await Details(transactions).ToListAsync(ct);
    }

    public Task<TransactionResponse?> GetAsync(Guid id, CancellationToken ct) =>
        Details(db.Transactions.Where(t => t.Id == id)).SingleOrDefaultAsync(ct);

    private Task<Transaction?> PairAsync(Transaction item, CancellationToken ct) =>
        db.Transactions.Include(t => t.Wallet)
            .SingleOrDefaultAsync(t => t.Id == item.TransferDestinationId || t.TransferDestinationId == item.Id, ct);

    // A hidden wallet does not delete its transactions. Only a real tombstone makes the
    // remaining side the last one. Look up the original link without relaxing ownership.
    private async Task<Transaction?> FeeForDeletionAsync(Transaction item, Transaction? pair, CancellationToken ct)
    {
        var feeId = item.TransferFeeId ?? pair?.TransferFeeId;
        if (pair is null)
        {
            var deleted = db.Transactions.IgnoreQueryFilters(["Live", "VisibleWallet"]).Where(t => t.IsDeleted);
            if (item.TransferDestinationId is Guid destinationId)
            {
                if (feeId is null || !await deleted.AnyAsync(t => t.Id == destinationId, ct)) return null;
            }
            else
            {
                feeId = await deleted.Where(t => t.TransferDestinationId == item.Id)
                    .Select(t => t.TransferFeeId).SingleOrDefaultAsync(ct);
            }
        }
        return feeId is Guid id ? await db.Transactions.SingleOrDefaultAsync(t => t.Id == id, ct) : null;
    }

    public async Task<TransactionImpact?> ImpactAsync(Guid id, bool deleting, CancellationToken ct)
    {
        var item = await db.Transactions.SingleOrDefaultAsync(t => t.Id == id, ct);
        if (item is null) return null;
        var pair = await PairAsync(item, ct);
        var fee = deleting ? await FeeForDeletionAsync(item, pair, ct) : null;
        var affected = new[] { item, pair, fee }.OfType<Transaction>().ToArray();
        return new(affected.Length, affected.Select(t => t.WalletId).Distinct().ToArray(),
            pair?.AmountMinor, fee?.WalletId, fee?.AmountMinor);
    }

    private Transaction Add(Guid walletId, Guid categoryId, long amount, DatedRequest request, string? note)
    {
        var item = new Transaction
        {
            OwnerId = db.OwnerId,
            CreatedBy = db.OwnerId,
            LastEditedBy = db.OwnerId,
            ClientUpdatedAt = clock.GetUtcNow().UtcDateTime,
            WalletId = walletId,
            CategoryId = categoryId,
            AmountMinor = amount,
            OccurredAt = request.OccurredAt!.Value,
            LocalDate = request.LocalDate!.Value,
            Note = note
        };
        db.Transactions.Add(item);
        return item;
    }

    private void Touch(Transaction item)
    {
        item.LastEditedBy = db.OwnerId;
        item.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
    }

    internal static void SetReportFlag(Transaction item, bool? manual, bool? defaultValue = null)
    {
        if (manual is bool include)
        {
            item.IncludeInReports = include;
            item.ReportFlagOverridden = true;
        }
        else if (!item.ReportFlagOverridden && defaultValue.HasValue)
        {
            item.IncludeInReports = defaultValue.Value;
        }
    }

    public async Task<TransactionWrite> SaveAsync(Guid? id, TransactionRequest request, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var walletId = request.WalletId!.Value;
        var categoryId = request.CategoryId!.Value;
        var existing = id is null ? null : await db.Transactions.Include(t => t.Wallet).SingleOrDefaultAsync(t => t.Id == id, ct);
        if (id is not null && existing is null) return new();
        var pair = existing is null ? null : await PairAsync(existing, ct);
        if ((pair is not null && !request.ApplyToPair.HasValue) || (pair is null && request.ApplyToPair == true))
            return new(Conflict: true);
        if (pair is not null && walletId != existing!.WalletId) return new(InvalidField: "walletId");
        if (pair is not null && categoryId != existing!.CategoryId) return new(InvalidField: "categoryId");

        var (allowed, defaultFlag) = await CheckReferencesAsync(existing, walletId, categoryId, request.EventId,
            request.ParticipantId, automatic: false, ct);
        if (!allowed)
            return new();

        var item = existing ?? Add(walletId, categoryId, request.AmountMinor, request, request.Note);
        if (pair is not null && !UpdateTransfer(item, pair, request))
            return new(InvalidField: "pairedAmountMinor");
        if (existing is not null)
        {
            Touch(item);
            item.WalletId = walletId;
            item.CategoryId = categoryId;
            item.AmountMinor = request.AmountMinor;
            item.OccurredAt = request.OccurredAt!.Value;
            item.LocalDate = request.LocalDate!.Value;
            if (request.HasNote && item.Note != request.Note)
            {
                item.Note = request.Note;
                item.GeneratedNote = null;
            }
        }
        if (request.HasEvent) item.EventId = request.EventId;
        if (request.HasParticipant) item.ParticipantId = request.ParticipantId;
        SetReportFlag(item, request.IncludeInReports, defaultFlag);
        await db.SaveChangesAsync(ct);
        var result = await GetAsync(item.Id, ct);
        await tx.CommitAsync(ct);
        return new(result);
    }

    internal async Task<(bool Allowed, bool? DefaultFlag)> CheckReferencesAsync(Transaction? existing, Guid walletId,
        Guid categoryId, Guid? eventId, Guid? participantId, bool automatic, CancellationToken ct,
        HistoricalTransactionReferences history = default)
    {
        // An existing entry can keep its references after restrictions change.
        if (existing?.WalletId != walletId)
        {
            var eligible = history.Wallet ? db.Wallets.IgnoreQueryFilters(["Live"]) : db.Wallets.Where(w => !w.IsArchived);
            if (!await eligible.AnyAsync(w => w.Id == walletId, ct)) return (false, null);
        }
        var categoryChanged = existing?.CategoryId != categoryId;
        bool? defaultFlag = null;
        if (existing?.WalletId != walletId || categoryChanged)
        {
            var category = await categories.GetAsync(categoryId, ct, includeDebt: true);
            if (category is null || (!automatic && ((existing is null && category.HiddenFromCreation)
                || (category.WalletIds is { } allowed && !allowed.Contains(walletId)))))
                return (false, null);
            if (categoryChanged) defaultFlag = category.Type != "debt";
        }
        var events = history.Event ? db.Events.IgnoreQueryFilters(["Live"]) : db.Events;
        var participants = history.Participant ? db.Participants.IgnoreQueryFilters(["Live"]) : db.Participants;
        if (eventId is Guid eventKey && existing?.EventId != eventKey && !await events.AnyAsync(e => e.Id == eventKey, ct))
            return (false, null);
        if (participantId is Guid participant && existing?.ParticipantId != participant &&
            !await participants.AnyAsync(p => p.Id == participant, ct))
            return (false, null);
        return (true, defaultFlag);
    }

    private void SoftDelete(Transaction item)
    {
        item.IsDeleted = true;
        Touch(item);
    }

    public async Task<bool?> DeleteAsync(Guid id, bool? applyToPair, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var item = await db.Transactions.SingleOrDefaultAsync(t => t.Id == id, ct);
        if (item is null) return false;
        var pair = await PairAsync(item, ct);
        if ((pair is not null && !applyToPair.HasValue) || (pair is null && applyToPair == true)) return null;
        var fee = pair is null || applyToPair == true ? await FeeForDeletionAsync(item, pair, ct) : null;
        // A stale single-side choice must not accidentally delete the last side and its fee.
        if (fee is not null && applyToPair == false) return null;
        SoftDelete(item);
        if (pair is not null && applyToPair == true) SoftDelete(pair);
        if (fee is not null) SoftDelete(fee);
        await db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return true;
    }
}

internal static class TransactionQueries
{
    public static IQueryable<Transaction> ForWallets(this IQueryable<Transaction> transactions, Guid? walletId,
        bool respectWalletExclusions)
    {
        if (walletId is Guid id) return transactions.Where(t => t.WalletId == id);
        return respectWalletExclusions ? transactions.Where(t => !t.Wallet.ExcludeFromTotal) : transactions;
    }

    public static IQueryable<Transaction> InPeriod(this IQueryable<Transaction> transactions, PeriodQuery query)
    {
        // Keep each boundary in its supplied offset. UTC conversion can change the calendar day.
        if (query.From is { } from)
        {
            var first = DateOnly.FromDateTime(from.Date);
            transactions = transactions.Where(t => t.LocalDate >= first);
        }
        if (query.To is { } to)
        {
            var end = DateOnly.FromDateTime(to.Date);
            transactions = transactions.Where(t => t.LocalDate < end);
        }
        return transactions;
    }
}
