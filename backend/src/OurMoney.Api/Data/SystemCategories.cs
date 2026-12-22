using Microsoft.EntityFrameworkCore;

namespace OurMoney.Api.Data;

internal static class SystemCategories
{
    private sealed record Definition(string Type, string Key, string? DebtDirection = null);

    private static readonly Definition[] Definitions =
    [
        new("expense", "expense.sent_money"),
        new("expense", "expense.withdraw"),
        new("expense", "expense.lost"),
        new("expense", "expense.other"),
        new("income", "income.received_money"),
        new("income", "income.deposit"),
        new("income", "income.profit"),
        new("income", "income.other"),
        new("debt", "debt.lend", "outflow"),
        new("debt", "debt.collect", "inflow"),
        new("debt", "debt.borrow", "inflow"),
        new("debt", "debt.repay", "outflow")
    ];

    public static bool IsDefined(Category category) =>
        category.SystemKey != null && Definitions.Contains(new Definition(category.Type, category.SystemKey, category.DebtDirection));

    // EF also invokes these hooks when targeting an older migration. That schema
    // cannot accept inserts from the current category model.
    public static void Seed(DbContext db, bool _)
    {
        if (!db.Database.GetPendingMigrations().Any() && AddMissing(db, ExistingKeys(db).ToHashSet()))
        {
            db.SaveChanges();
        }
    }

    public static async Task SeedAsync(DbContext db, bool _, CancellationToken cancellationToken)
    {
        if (!(await db.Database.GetPendingMigrationsAsync(cancellationToken)).Any()
            && AddMissing(db, await ExistingKeys(db).ToHashSetAsync(cancellationToken)))
        {
            await db.SaveChangesAsync(cancellationToken);
        }
    }

    private static IQueryable<string> ExistingKeys(DbContext db) =>
        db.Set<Category>().IgnoreQueryFilters(["Owner"])
            .Where(c => c.OwnerId == null).Select(c => c.SystemKey!);

    private static bool AddMissing(DbContext db, HashSet<string> existing)
    {
        var now = DateTime.UtcNow;
        var added = false;
        foreach (var (type, key, direction) in Definitions)
        {
            if (existing.Contains(key))
            {
                continue;
            }

            db.Add(new Category { Type = type, SystemKey = key, DebtDirection = direction, ClientUpdatedAt = now });
            added = true;
        }
        return added;
    }
}
