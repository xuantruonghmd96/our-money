using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed class IconPackService(MoneyDbContext db, TimeProvider clock)
{
    private sealed record CatalogEntry(string Key, string Pack);
    private static readonly string[] Defaults = ["basic", "system", "banks", "ewallets"];
    private static readonly Dictionary<string, string> Catalog = Load();

    private static Dictionary<string, string> Load()
    {
        using var stream = typeof(IconPackService).Assembly.GetManifestResourceStream("OurMoney.Api.Icons.json")!;
        return JsonSerializer.Deserialize<CatalogEntry[]>(stream, JsonSerializerOptions.Web)!
            .ToDictionary(i => i.Key, i => i.Pack);
    }

    private IQueryable<string> Grants => db.UserIconPacks.Where(p => p.RevokedAt == null).Select(p => p.PackKey);

    public async Task<string[]> ListAsync(CancellationToken ct) =>
        Defaults.Union(await Grants.OrderBy(k => k).ToListAsync(ct)).ToArray();

    public async Task<bool> CanUseAsync(string? icon, CancellationToken ct) =>
        icon is null || (Catalog.TryGetValue(icon, out var pack)
            && (Defaults.Contains(pack) || await Grants.AnyAsync(k => k == pack, ct)));

    // Operator command only. There is deliberately no HTTP route for assigning packs.
    public async Task SetAccessAsync(Guid userId, string key, bool grant)
    {
        if (!Catalog.ContainsValue(key) || Defaults.Contains(key))
            throw new ArgumentException("Expected an optional icon pack.", nameof(key));
        if (!await db.Users.AnyAsync(u => u.Id == userId))
            throw new ArgumentException("Unknown account.", nameof(userId));

        var row = await db.UserIconPacks.IgnoreQueryFilters(["Owner"])
            .SingleOrDefaultAsync(p => p.UserId == userId && p.PackKey == key);
        var now = clock.GetUtcNow().UtcDateTime;
        if (grant)
        {
            if (row is null)
                db.UserIconPacks.Add(new UserIconPack { UserId = userId, PackKey = key, GrantedAt = now, GrantSource = "manual" });
            else if (row.RevokedAt.HasValue)
                (row.GrantedAt, row.GrantSource, row.RevokedAt) = (now, "manual", null);
        }
        else if (row is { RevokedAt: null })
        {
            row.RevokedAt = now;
        }
        await db.SaveChangesAsync();
    }
}
