using Microsoft.EntityFrameworkCore;

namespace OurMoney.Api.Data;

internal static class SystemCategories
{
    private static readonly (string Type, string Key)[] Definitions =
    [
        ("expense", "expense.sent_money"),
        ("expense", "expense.withdraw"),
        ("expense", "expense.lost"),
        ("expense", "expense.other"),
        ("income", "income.received_money"),
        ("income", "income.deposit"),
        ("income", "income.profit"),
        ("income", "income.other")
    ];

    public static bool IsDefined(Category category) =>
        category.SystemKey != null && Definitions.Contains((category.Type, category.SystemKey));

    // EF tooling uses the synchronous hook. Both hooks insert only missing keys.
    public static void Seed(DbContext db, bool _)
    {
        if (AddMissing(db, ExistingKeys(db).ToHashSet()))
        {
            db.SaveChanges();
        }
    }

    public static async Task SeedAsync(DbContext db, bool _, CancellationToken cancellationToken)
    {
        if (AddMissing(db, await ExistingKeys(db).ToHashSetAsync(cancellationToken)))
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
        foreach (var (type, key) in Definitions)
        {
            if (existing.Contains(key))
            {
                continue;
            }

            db.Add(new Category { OwnerId = null, Type = type, SystemKey = key, ClientUpdatedAt = now });
            added = true;
        }
        return added;
    }
}
