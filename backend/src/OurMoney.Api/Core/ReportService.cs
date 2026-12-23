using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record CategoryTotal(Guid CategoryId, string Type, decimal AmountMinor);

public sealed record ReportResponse(DateTimeOffset? From, DateTimeOffset? To, string Currency,
    decimal InflowMinor, decimal OutflowMinor, IReadOnlyList<CategoryTotal> Categories, IReadOnlyList<string> OmittedCurrencies)
{
    public decimal NetMinor => InflowMinor - OutflowMinor;
}

public sealed class ReportService(MoneyDbContext db)
{
    public async Task<ReportResponse?> GetAsync(ReportQuery query, CancellationToken ct)
    {
        var currency = query.Currency;
        if (query.WalletId is Guid id)
        {
            currency = await db.Wallets.Where(w => w.Id == id).Select(w => w.Currency).SingleOrDefaultAsync(ct);
            if (currency is null)
            {
                return null;
            }
        }

        // One SQL statement keeps the breakdown, totals and currency exclusions consistent.
        var groups = await db.Transactions.InPeriod(query)
            .Where(t => t.IncludeInReports && t.Category.Type != "debt")
            .GroupBy(t => new { t.Wallet.Currency, t.CategoryId, t.Category.Type })
            .Select(g => new { g.Key.Currency, g.Key.CategoryId, g.Key.Type, Amount = g.Sum(t => (decimal)t.AmountMinor) })
            .ToListAsync(ct);

        var categories = groups.Where(g => g.Currency == currency)
            .OrderByDescending(g => g.Amount).ThenBy(g => g.CategoryId)
            .Select(g => new CategoryTotal(g.CategoryId, g.Type, g.Amount)).ToList();
        var omitted = groups.Where(g => g.Currency != currency).Select(g => g.Currency)
            .Distinct().Order(StringComparer.Ordinal).ToList();

        return new ReportResponse(query.From, query.To, currency!,
            categories.Where(c => c.Type == "income").Sum(c => c.AmountMinor),
            categories.Where(c => c.Type == "expense").Sum(c => c.AmountMinor),
            categories, omitted);
    }
}
