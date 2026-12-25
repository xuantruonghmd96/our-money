using Microsoft.EntityFrameworkCore;

namespace OurMoney.Api.Data;

internal static class SystemCategories
{
    private sealed record Definition(string Key, string? DebtDirection = null)
    {
        public string Type => Key[..Key.IndexOf('.')];

        public string? ParentKey
        {
            get
            {
                var separator = Key.LastIndexOf('.');
                return separator == Key.IndexOf('.') ? null : Key[..separator];
            }
        }
    }

    // This is the default order for new accounts. Keep each parent before its children.
    private static readonly Definition[] Definitions =
    [
        new("expense.food_and_drink"),
        new("expense.food_and_drink.meals"),
        new("expense.food_and_drink.snacks"),

        new("expense.entertainment"),
        new("expense.entertainment.food_and_drink"),
        new("expense.entertainment.coffee"),
        new("expense.entertainment.parking"),
        new("expense.entertainment.accommodation"),
        new("expense.entertainment.tickets"),
        new("expense.entertainment.vehicle_rental"),
        new("expense.entertainment.flights"),
        new("expense.entertainment.movies"),
        new("expense.entertainment.games"),

        new("expense.health"),
        new("expense.health.laundry"),
        new("expense.health.personal_care"),
        new("expense.health.sports"),
        new("expense.health.haircuts"),
        new("expense.health.medicine"),
        new("expense.health.medical_care"),

        new("expense.shopping"),
        new("expense.shopping.home_and_living"),
        new("expense.shopping.sports_equipment"),
        new("expense.shopping.clothing"),
        new("expense.shopping.footwear"),
        new("expense.shopping.accessories"),
        new("expense.shopping.electronics"),
        new("expense.shopping.vehicles_and_accessories"),
        new("expense.shopping.software"),

        new("expense.gifts_and_donations"),
        new("expense.gifts_and_donations.gifts"),
        new("expense.gifts_and_donations.lucky_money"),
        new("expense.gifts_and_donations.tips"),
        new("expense.gifts_and_donations.charity"),
        new("expense.gifts_and_donations.weddings"),
        new("expense.gifts_and_donations.funerals"),

        new("expense.family"),
        new("expense.family.home_repairs"),
        new("expense.family.parents"),
        new("expense.family.children"),
        new("expense.family.pets"),

        new("expense.transport"),
        new("expense.transport.fuel"),
        new("expense.transport.oil_change"),
        new("expense.transport.maintenance"),
        new("expense.transport.vehicle_wash"),
        new("expense.transport.taxi"),
        new("expense.transport.traffic_fines"),

        new("expense.bills_and_utilities"),
        new("expense.bills_and_utilities.house_rental"),
        new("expense.bills_and_utilities.electricity"),
        new("expense.bills_and_utilities.water"),
        new("expense.bills_and_utilities.internet"),
        new("expense.bills_and_utilities.gas"),
        new("expense.bills_and_utilities.monthly_parking"),
        new("expense.bills_and_utilities.phone"),
        new("expense.bills_and_utilities.tv"),

        new("expense.education"),
        new("expense.education.courses"),
        new("expense.education.books"),
        new("expense.education.school_supplies"),

        new("expense.insurance"),
        new("expense.insurance.health_insurance"),

        new("expense.investment"),
        new("expense.investment.lottery_tickets"),

        new("expense.sent_money"),
        new("expense.withdraw"),
        new("expense.lost"),
        new("expense.other"),

        new("income.salary"),
        new("income.side_work"),
        new("income.bonus"),
        new("income.gifts_received"),
        new("income.sales"),
        new("income.received_money"),
        new("income.deposit"),
        new("income.profit"),
        new("income.other"),

        new("debt.lend", "outflow"),
        new("debt.collect", "inflow"),
        new("debt.borrow", "inflow"),
        new("debt.repay", "outflow")
    ];

    public static bool IsDefined(Category category) =>
        category.SystemKey != null && Definitions.Any(definition =>
            definition.Key == category.SystemKey && definition.Type == category.Type
            && definition.DebtDirection == category.DebtDirection
            && (definition.ParentKey is null) == (category.ParentId is null));

    public static async Task<Guid[]> DefaultOrderAsync(MoneyDbContext db, CancellationToken ct)
    {
        var idsByKey = await ExistingCategories(db).ToDictionaryAsync(c => c.SystemKey, c => c.Id, ct);
        return Definitions.Where(definition => idsByKey.ContainsKey(definition.Key))
            .Select(definition => idsByKey[definition.Key]).ToArray();
    }

    // EF also invokes these hooks when targeting an older migration. That schema
    // cannot accept inserts from the current category model.
    public static void Seed(DbContext db, bool _)
    {
        if (!db.Database.GetPendingMigrations().Any()
            && AddMissing(db, ExistingCategories(db).ToDictionary(c => c.SystemKey, c => c.Id)))
        {
            db.SaveChanges();
        }
    }

    public static async Task SeedAsync(DbContext db, bool _, CancellationToken cancellationToken)
    {
        if (!(await db.Database.GetPendingMigrationsAsync(cancellationToken)).Any()
            && AddMissing(db, await ExistingCategories(db).ToDictionaryAsync(c => c.SystemKey, c => c.Id, cancellationToken)))
        {
            await db.SaveChangesAsync(cancellationToken);
        }
    }

    private static IQueryable<CategoryId> ExistingCategories(DbContext db) =>
        db.Set<Category>().IgnoreQueryFilters(["Owner"])
            .Where(c => c.OwnerId == null).Select(c => new CategoryId(c.SystemKey!, c.Id));

    private sealed record CategoryId(string SystemKey, Guid Id);

    private static bool AddMissing(DbContext db, Dictionary<string, Guid> idsByKey)
    {
        var now = DateTime.UtcNow;
        var added = false;
        foreach (var definition in Definitions)
        {
            if (idsByKey.ContainsKey(definition.Key))
            {
                continue;
            }

            var category = new Category
            {
                Id = Guid.CreateVersion7(),
                Type = definition.Type,
                SystemKey = definition.Key,
                DebtDirection = definition.DebtDirection,
                ParentId = definition.ParentKey is { } parentKey ? idsByKey[parentKey] : null,
                ClientUpdatedAt = now
            };
            db.Add(category);
            idsByKey.Add(definition.Key, category.Id);
            added = true;
        }
        return added;
    }
}
