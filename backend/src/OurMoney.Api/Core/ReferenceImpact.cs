using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record ReferenceImpact(int TransactionCount, Guid[] WalletIds)
{
    internal static async Task<ReferenceImpact> CountAsync(IQueryable<Transaction> entries, CancellationToken ct)
    {
        var wallets = await entries.GroupBy(t => t.WalletId)
            .Select(g => new { Id = g.Key, Count = g.Count() }).ToListAsync(ct);
        return new(wallets.Sum(w => w.Count), wallets.Select(w => w.Id).ToArray());
    }
}
