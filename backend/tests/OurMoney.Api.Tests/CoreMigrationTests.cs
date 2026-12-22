using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

// A dedicated fixture keeps the downgrade isolated from all other tests.
public class CoreMigrationTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    [Fact]
    public async Task UpgradePreservesExistingCategoriesAndExcludedEntries()
    {
        var owner = Guid.CreateVersion7();
        await using var db = api.OpenDatabase(owner);
        const string email = "upgrade@example.com";
        var account = new User
        {
            Id = owner,
            Email = email,
            NormalizedEmail = email.ToUpperInvariant(),
            UserName = email,
            NormalizedUserName = email.ToUpperInvariant(),
            ClientUpdatedAt = DateTime.UnixEpoch
        };
        var wallet = new Wallet
        {
            Id = Guid.CreateVersion7(),
            Name = "Cash",
            Currency = "VND",
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch
        };
        var original = await db.Categories.Where(c => c.Type != "debt").OrderBy(c => c.SystemKey)
            .Select(c => new { c.Id, c.SystemKey, c.UpdatedAt }).ToListAsync();
        Assert.Equal(8, original.Count);
        var entry = new Transaction
        {
            OwnerId = owner,
            CreatedBy = owner,
            LastEditedBy = owner,
            ClientUpdatedAt = DateTime.UnixEpoch,
            WalletId = wallet.Id,
            CategoryId = original[0].Id,
            AmountMinor = 100_000,
            OccurredAt = DateTime.UnixEpoch,
            LocalDate = new DateOnly(1970, 1, 1),
            IncludeInReports = false
        };
        db.AddRange(account, wallet, entry);
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();

        await using var setup = api.OpenDatabase();
        await setup.Database.MigrateAsync("20261222031058_AuthenticationSessions");
        Assert.Equal(8, await setup.Database.SqlQueryRaw<int>("SELECT count(*)::int AS \"Value\" FROM categories").SingleAsync());
        setup.Database.Migrate();
        await setup.Database.MigrateAsync();
        Assert.Empty(await setup.Database.GetPendingMigrationsAsync());
        Assert.Equal(12, await db.Categories.CountAsync());
        Assert.Equal(original, await db.Categories.Where(c => c.Type != "debt").OrderBy(c => c.SystemKey)
            .Select(c => new { c.Id, c.SystemKey, c.UpdatedAt }).ToListAsync());
        var saved = await db.Transactions.SingleAsync();
        Assert.Equal(entry.Id, saved.Id);
        Assert.Equal(entry.CategoryId, saved.CategoryId);
        Assert.Equal(entry.AmountMinor, saved.AmountMinor);
        Assert.False(saved.IncludeInReports);
        Assert.True(saved.ReportFlagOverridden);
    }
}
