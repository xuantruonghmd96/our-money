using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record TransactionResponse(Guid Id, Guid WalletId, Guid CategoryId, string Type,
    string Currency, long AmountMinor, DateTime OccurredAt, DateOnly LocalDate, string? Note, bool IncludeInReports);

public sealed class TransactionService(MoneyDbContext db, TimeProvider clock, CategoryService categories)
{
    private static IQueryable<TransactionResponse> Details(IQueryable<Transaction> transactions) =>
        transactions.Select(t => new TransactionResponse(t.Id, t.WalletId, t.CategoryId, t.Category.Type,
            t.Wallet.Currency, t.AmountMinor, t.OccurredAt, t.LocalDate, t.Note, t.IncludeInReports));

    public async Task<List<TransactionResponse>?> ListAsync(PeriodQuery query, CancellationToken ct)
    {
        if (query.WalletId is Guid walletId && !await db.Wallets.AnyAsync(w => w.Id == walletId, ct))
        {
            return null;
        }

        var transactions = db.Transactions.InPeriod(query)
            .OrderByDescending(t => t.LocalDate).ThenByDescending(t => t.OccurredAt).ThenByDescending(t => t.Id);
        return await Details(transactions).ToListAsync(ct);
    }

    public Task<TransactionResponse?> GetAsync(Guid id, CancellationToken ct) =>
        Details(db.Transactions.Where(t => t.Id == id)).SingleOrDefaultAsync(ct);

    public async Task<TransactionResponse?> SaveAsync(Guid? id, TransactionRequest request, CancellationToken ct)
    {
        var walletId = request.WalletId!.Value;
        var categoryId = request.CategoryId!.Value;
        var existing = id is null ? null : await db.Transactions.SingleOrDefaultAsync(t => t.Id == id, ct);
        if (id is not null && existing is null) return null;
        // An existing entry can keep its wallet and category even after restrictions change.
        if (existing?.WalletId != walletId && !await db.Wallets.AnyAsync(w => w.Id == walletId && !w.IsArchived, ct))
            return null;
        if (existing?.WalletId != walletId || existing.CategoryId != categoryId)
        {
            var category = await categories.GetAsync(categoryId, ct);
            if (category is null || (id is null && category.HiddenFromCreation)
                || (category.WalletIds is { } wallets && !wallets.Contains(walletId)))
                return null;
        }

        var now = clock.GetUtcNow().UtcDateTime;
        Transaction transaction;
        if (existing is null)
        {
            transaction = new Transaction
            {
                OwnerId = db.OwnerId,
                CreatedBy = db.OwnerId,
                LastEditedBy = db.OwnerId,
                ClientUpdatedAt = now,
                WalletId = walletId,
                CategoryId = categoryId,
                AmountMinor = request.AmountMinor,
                OccurredAt = request.OccurredAt!.Value,
                LocalDate = request.LocalDate!.Value
            };
            db.Transactions.Add(transaction);
        }
        else
        {
            transaction = existing;
            transaction.LastEditedBy = db.OwnerId;
            transaction.ClientUpdatedAt = now;
            transaction.WalletId = walletId;
            transaction.CategoryId = categoryId;
            transaction.AmountMinor = request.AmountMinor;
            transaction.OccurredAt = request.OccurredAt!.Value;
            transaction.LocalDate = request.LocalDate!.Value;
        }

        transaction.Note = request.Note;
        if (request.IncludeInReports is bool include && include != transaction.IncludeInReports)
        {
            transaction.IncludeInReports = include;
            transaction.ReportFlagOverridden = true;
        }
        await db.SaveChangesAsync(ct);
        return await GetAsync(transaction.Id, ct);
    }

    public async Task<bool> DeleteAsync(Guid id, CancellationToken ct)
    {
        var transaction = await db.Transactions.SingleOrDefaultAsync(t => t.Id == id, ct);
        if (transaction is null)
        {
            return false;
        }

        transaction.IsDeleted = true;
        transaction.LastEditedBy = db.OwnerId;
        transaction.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
        return true;
    }
}

internal static class TransactionQueries
{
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
        return query.WalletId is Guid id ? transactions.Where(t => t.WalletId == id) : transactions;
    }
}
