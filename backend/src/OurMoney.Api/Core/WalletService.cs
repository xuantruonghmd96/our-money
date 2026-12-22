using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record WalletResponse(Guid Id, string Name, string Type, string Currency,
    decimal BalanceMinor, decimal ProjectedBalanceMinor, int TransactionCount);

public sealed class WalletService(MoneyDbContext db, TimeProvider clock)
{
    // Widen before SUM so several valid bigint amounts cannot overflow a bigint total.
    private IQueryable<WalletResponse> Balances(IQueryable<Wallet> wallets, DateOnly? asOf)
    {
        var cutoff = asOf ?? DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);
        var entries = db.Transactions.Select(t => new
        {
            t.WalletId,
            t.LocalDate,
            Amount = t.Category.Type == "income" ? (decimal)t.AmountMinor : -(decimal)t.AmountMinor
        });
        return wallets.Select(w => new WalletResponse(w.Id, w.Name, w.Type, w.Currency,
            entries.Where(t => t.WalletId == w.Id && t.LocalDate <= cutoff).Sum(t => t.Amount),
            entries.Where(t => t.WalletId == w.Id).Sum(t => t.Amount),
            entries.Count(t => t.WalletId == w.Id)));
    }

    public Task<List<WalletResponse>> ListAsync(DateOnly? asOf, CancellationToken ct) =>
        Balances(db.Wallets.OrderBy(w => w.Name).ThenBy(w => w.Id), asOf).ToListAsync(ct);

    public Task<WalletResponse?> GetAsync(Guid id, DateOnly? asOf, CancellationToken ct) =>
        Balances(db.Wallets.Where(w => w.Id == id), asOf).SingleOrDefaultAsync(ct);

    public async Task<WalletResponse> CreateAsync(CreateWalletRequest request, CancellationToken ct)
    {
        var wallet = new Wallet
        {
            OwnerId = db.OwnerId,
            Name = request.Name.Trim(),
            Currency = request.Currency,
            ClientUpdatedAt = clock.GetUtcNow().UtcDateTime
        };
        db.Wallets.Add(wallet);
        await db.SaveChangesAsync(ct);
        return new WalletResponse(wallet.Id, wallet.Name, wallet.Type, wallet.Currency, 0, 0, 0);
    }

    public async Task<WalletResponse?> RenameAsync(Guid id, RenameRequest request, CancellationToken ct)
    {
        var wallet = await db.Wallets.SingleOrDefaultAsync(w => w.Id == id, ct);
        if (wallet is null)
        {
            return null;
        }

        wallet.Name = request.Name.Trim();
        wallet.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
        return await GetAsync(id, null, ct);
    }

    public async Task<bool> DeleteAsync(Guid id, CancellationToken ct)
    {
        var wallet = await db.Wallets.SingleOrDefaultAsync(w => w.Id == id, ct);
        if (wallet is null)
        {
            return false;
        }

        wallet.IsDeleted = true;
        wallet.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
        return true;
    }
}
