using System.Data;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record ReportSettings(string BaseCurrency, int WeekStartsOn);

public sealed record CategoryTotal(Guid CategoryId, string Type, decimal AmountMinor);

public sealed record ReportResponse(DateTimeOffset? From, DateTimeOffset? To, string Currency,
    decimal InflowMinor, decimal OutflowMinor, IReadOnlyList<CategoryTotal> Categories,
    DebtTotals Debt, IReadOnlyList<string> OmittedCurrencies, decimal OpeningBalanceMinor, decimal EndingBalanceMinor)
{
    public decimal NetMinor => InflowMinor - OutflowMinor;
    public decimal NetIncomeMinor => EndingBalanceMinor - OpeningBalanceMinor;
}

public sealed record DebtTotals(decimal TheyOweYouMinor, decimal YouOweMinor)
{
    public decimal NetMinor => TheyOweYouMinor - YouOweMinor;

    public static DebtTotals FromBalances(IEnumerable<decimal> balances)
    {
        decimal receivable = 0, payable = 0;
        foreach (var balance in balances)
        {
            if (balance > 0) receivable += balance;
            else payable -= balance;
        }
        return new(receivable, payable);
    }
}

public sealed record DebtBalance(Guid? ParticipantId, string? ParticipantName, string? Avatar,
    decimal BalanceMinor, DateOnly LastLocalDate, Guid LastCategoryId);

public sealed record DebtBalances(string Currency, DebtTotals Totals, IReadOnlyList<DebtBalance> People,
    IReadOnlyList<string> OmittedCurrencies);

public sealed class ReportService(MoneyDbContext db, TimeProvider clock)
{
    private IQueryable<User> Account => db.Users.Where(u => u.Id == db.OwnerId);

    public Task<ReportSettings?> GetSettingsAsync(CancellationToken ct) =>
        Account.Select(u => new ReportSettings(u.BaseCurrency, (int)u.WeekStartsOn)).SingleOrDefaultAsync(ct);

    public async Task<ReportSettings?> UpdateSettingsAsync(ReportSettingsRequest request, CancellationToken ct)
    {
        var user = await Account.SingleOrDefaultAsync(ct);
        if (user is null) return null;

        ApplySettings(user, request.BaseCurrency, request.WeekStartsOn!.Value, clock.GetUtcNow().UtcDateTime);
        await db.SaveChangesAsync(ct);
        return new(user.BaseCurrency, (int)user.WeekStartsOn);
    }

    internal static void ApplySettings(User user, string baseCurrency, int weekStartsOn, DateTime timestamp)
    {
        user.BaseCurrency = baseCurrency;
        user.WeekStartsOn = (DayOfWeek)weekStartsOn;
        user.ClientUpdatedAt = timestamp;
        // Prevent a concurrent Identity update from writing back stale preferences.
        user.ConcurrencyStamp = Guid.NewGuid().ToString();
    }

    public async Task<ReportResponse?> GetAsync(ReportQuery query, CancellationToken ct)
    {
        await using var snapshot = await db.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, ct);
        var settings = await GetSettingsAsync(ct);
        if (settings is null) return null;

        var currency = query.Currency ?? settings.BaseCurrency;
        if (query.WalletId is Guid id)
        {
            var walletCurrency = await db.Wallets.Where(w => w.Id == id).Select(w => w.Currency).SingleOrDefaultAsync(ct);
            if (walletCurrency is null) return null;
            if (query.Period is null) currency = walletCurrency;
        }

        var range = query.ResolvePeriod((DayOfWeek)settings.WeekStartsOn, DateOnly.FromDateTime(clock.GetUtcNow().UtcDateTime));
        var entries = db.Transactions.ForWallets(query.WalletId, respectWalletExclusions: true);
        var groups = await AggregateAsync(entries.InPeriod(range), details: false, ct);
        var opening = range.From is not { } start ? [] : await entries
            .InPeriod(new PeriodQuery { To = start })
            .GroupBy(t => t.Wallet.Currency)
            .Select(g => new
            {
                Currency = g.Key,
                Amount = g.Sum(t => t.Category.Type == "income" || t.Category.DebtDirection == "inflow"
                    ? (decimal)t.AmountMinor : -(decimal)t.AmountMinor)
            }).ToListAsync(ct);
        await snapshot.CommitAsync(ct);

        var inCurrency = groups.Where(g => g.Currency == currency).ToList();
        var categories = inCurrency.Where(g => g.Type != "debt" && g.Included)
            .OrderByDescending(g => g.Amount).ThenBy(g => g.CategoryId)
            .Select(g => new CategoryTotal(g.CategoryId!.Value, g.Type, g.Amount)).ToList();
        var debt = DebtTotals.FromBalances(inCurrency.Where(g => g.Type == "debt").Select(g => g.Amount));
        var openingBalance = opening.Where(g => g.Currency == currency).Sum(g => g.Amount);
        var movement = inCurrency.Sum(g => g.Type == "income" ? g.Amount : -g.Amount);

        return new(range.From, range.To, currency,
            categories.Where(c => c.Type == "income").Sum(c => c.AmountMinor),
            categories.Where(c => c.Type == "expense").Sum(c => c.AmountMinor),
            categories, debt, OmittedCurrencies(groups.Select(g => g.Currency).Concat(opening.Select(g => g.Currency)), currency),
            openingBalance, openingBalance + movement);
    }

    public async Task<DebtBalances?> GetDebtsAsync(CancellationToken ct)
    {
        var settings = await GetSettingsAsync(ct);
        if (settings is null) return null;

        var entries = db.Transactions.Where(t => t.Category.Type == "debt");
        var groups = await AggregateAsync(entries, details: true, ct);
        var people = groups.Where(g => g.Currency == settings.BaseCurrency)
            .OrderBy(g => g.Amount == 0).ThenByDescending(g => g.LastLocalDate).ThenBy(g => g.ParticipantId)
            .Select(g => new DebtBalance(g.ParticipantId, g.Name, g.Avatar, g.Amount, g.LastLocalDate, g.LastCategoryId))
            .ToList();
        return new(settings.BaseCurrency, DebtTotals.FromBalances(people.Select(p => p.BalanceMinor)),
            people, OmittedCurrencies(groups.Select(g => g.Currency), settings.BaseCurrency));
    }

    private sealed record EntryGroup(string Currency, string Type, bool Included, Guid? CategoryId, Guid? ParticipantId,
        string? Name, string? Avatar, decimal Amount, DateOnly LastLocalDate, Guid LastCategoryId);

    private static string[] OmittedCurrencies(IEnumerable<string> currencies, string currency) =>
        currencies.Where(c => c != currency).Distinct().Order(StringComparer.Ordinal).ToArray();

    private Task<List<EntryGroup>> AggregateAsync(IQueryable<Transaction> entries, bool details, CancellationToken ct)
    {
        // Group ordinary entries by category and debt by live person. The left join keeps
        // missing and deleted participants in one anonymous balance. Never mix currencies.
        var groups =
            from t in entries
            join person in db.Participants on (t.Category.Type == "debt" ? t.ParticipantId : null) equals person.Id into people
            from p in people.DefaultIfEmpty()
            group t by new
            {
                t.Wallet.Currency,
                t.Category.Type,
                Included = t.Category.Type == "debt" || t.IncludeInReports,
                CategoryId = t.Category.Type == "debt" ? (Guid?)null : t.CategoryId,
                ParticipantId = (Guid?)p.Id,
                Name = details ? p.Name : null,
                Avatar = details ? p.Avatar : null
            } into g
            select new EntryGroup(g.Key.Currency, g.Key.Type, g.Key.Included, g.Key.CategoryId, g.Key.ParticipantId,
                g.Key.Name, g.Key.Avatar,
                // Debt has the opposite sign from its effect on the wallet. Widen before summing.
                g.Sum(t => t.Category.DebtDirection == "inflow" ? -(decimal)t.AmountMinor : (decimal)t.AmountMinor),
                details ? g.Max(t => t.LocalDate) : default,
                details ? g.OrderByDescending(t => t.LocalDate).ThenByDescending(t => t.OccurredAt)
                    .ThenByDescending(t => t.Id).Select(t => t.CategoryId).First() : default);
        return groups.ToListAsync(ct);
    }
}
