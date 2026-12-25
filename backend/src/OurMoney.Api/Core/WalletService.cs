using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record WalletResponse(Guid Id, string Name, string Type, string Currency,
    decimal BalanceMinor, decimal ProjectedBalanceMinor, int TransactionCount,
    string? Icon, long? CreditLimitMinor, bool IsArchived, bool ExcludeFromTotal)
{
    public decimal? AmountOwedMinor => Type == "credit" ? Math.Max(0, -BalanceMinor) : null;
    public decimal? AvailableCreditMinor => CreditLimitMinor + BalanceMinor;
}

public sealed record WalletWrite(WalletResponse? Wallet = null, string? InvalidField = null);

public sealed class WalletService(MoneyDbContext db, TimeProvider clock, IconPackService icons)
{
    // Widen before SUM so several valid bigint amounts cannot overflow a bigint total.
    private IQueryable<WalletResponse> Balances(IQueryable<Wallet> wallets, DateOnly? asOf)
    {
        var cutoff = asOf ?? DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime);
        var entries = db.Transactions.Select(t => new
        {
            t.WalletId,
            t.LocalDate,
            Amount = t.Category.Type == "income" || t.Category.DebtDirection == "inflow" ? (decimal)t.AmountMinor : -(decimal)t.AmountMinor
        });
        return wallets.Select(w => new WalletResponse(w.Id, w.Name, w.Type, w.Currency,
            entries.Where(t => t.WalletId == w.Id && t.LocalDate <= cutoff).Sum(t => t.Amount),
            entries.Where(t => t.WalletId == w.Id).Sum(t => t.Amount),
            entries.Count(t => t.WalletId == w.Id), w.Icon, w.CreditLimitMinor, w.IsArchived, w.ExcludeFromTotal));
    }

    public Task<List<WalletResponse>> ListAsync(DateOnly? asOf, CancellationToken ct) =>
        Balances(db.Wallets.OrderBy(w => w.Name).ThenBy(w => w.Id), asOf).ToListAsync(ct);

    public Task<WalletResponse?> GetAsync(Guid id, DateOnly? asOf, CancellationToken ct) =>
        Balances(db.Wallets.Where(w => w.Id == id), asOf).SingleOrDefaultAsync(ct);

    public async Task<WalletWrite> CreateAsync(CreateWalletRequest request, CancellationToken ct)
    {
        if (!await icons.CanUseAsync(request.Icon, ct))
            return new(InvalidField: "icon");

        var now = clock.GetUtcNow().UtcDateTime;
        var wallet = new Wallet
        {
            OwnerId = db.OwnerId,
            Name = request.Name.Trim(),
            Type = request.Type,
            Currency = request.Currency,
            Icon = request.Icon,
            CreditLimitMinor = request.CreditLimitMinor,
            ExcludeFromTotal = request.ExcludeFromTotal,
            ClientUpdatedAt = now
        };
        db.Wallets.Add(wallet);
        if (request.OpeningBalanceMinor != 0)
        {
            var key = request.OpeningBalanceMinor < 0 ? "expense.other" : "income.other";
            var categoryId = await db.Categories.Where(c => c.SystemKey == key).Select(c => c.Id).SingleAsync(ct);
            db.Transactions.Add(new Transaction
            {
                OwnerId = db.OwnerId,
                CreatedBy = db.OwnerId,
                LastEditedBy = db.OwnerId,
                WalletId = wallet.Id,
                CategoryId = categoryId,
                AmountMinor = Math.Abs(request.OpeningBalanceMinor),
                Note = "Opening balance",
                GeneratedNote = "openingBalance",
                IncludeInReports = false,
                LocalDate = request.LocalDate!.Value,
                OccurredAt = now,
                ClientUpdatedAt = now
            });
        }
        await db.SaveChangesAsync(ct);
        return new(await GetAsync(wallet.Id, request.LocalDate, ct));
    }

    public async Task<WalletWrite> UpdateAsync(Guid id, UpdateWalletRequest request, CancellationToken ct)
    {
        var wallet = await db.Wallets.SingleOrDefaultAsync(w => w.Id == id, ct);
        if (wallet is null)
            return new();
        if (wallet.Type != "credit" && request.CreditLimitMinor.HasValue)
            return new(InvalidField: "creditLimitMinor");
        if (request.HasIcon && wallet.Icon != request.Icon && !await icons.CanUseAsync(request.Icon, ct))
            return new(InvalidField: "icon");

        wallet.Name = request.Name.Trim();
        if (request.HasIcon) wallet.Icon = request.Icon;
        if (request.HasLimit) wallet.CreditLimitMinor = request.CreditLimitMinor;
        wallet.IsArchived = request.IsArchived ?? wallet.IsArchived;
        wallet.ExcludeFromTotal = request.ExcludeFromTotal ?? wallet.ExcludeFromTotal;
        wallet.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
        return new(await GetAsync(id, null, ct));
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
