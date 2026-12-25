using Microsoft.EntityFrameworkCore;
using Npgsql;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

public sealed class CoreMigrationFixture : ApiFixture
{
    internal const string PreviousSchema = "20261222104728_CompleteCoreModel";
    protected override string TargetMigration => PreviousSchema;
}

public class CoreMigrationTests(CoreMigrationFixture api) : IClassFixture<CoreMigrationFixture>
{
    [Fact]
    public async Task UpgradePreservesExistingCategoriesAndExcludedEntries()
    {
        await using var setup = api.OpenDatabase();
        var legacyKeys = new[]
        {
            "expense.lost", "expense.other", "expense.sent_money", "expense.withdraw",
            "income.deposit", "income.other", "income.profit", "income.received_money"
        };
        setup.AddRange(legacyKeys.Select(key => new Category
        {
            Type = key[..key.IndexOf('.')],
            SystemKey = key,
            ClientUpdatedAt = DateTime.UnixEpoch
        }));
        await setup.SaveChangesAsync();
        setup.ChangeTracker.Clear();

        var owner = Guid.CreateVersion7();
        await using var db = api.OpenDatabase(owner);
        const string email = "upgrade@example.com";
        var normalized = email.ToUpperInvariant();
        var wallet = new Wallet
        {
            Id = Guid.CreateVersion7(),
            Name = "Cash",
            Currency = "VND",
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch
        };
        var original = await db.Categories.OrderBy(c => c.SystemKey)
            .Select(c => new { c.Id, c.SystemKey, c.UpdatedAt }).ToListAsync();
        Assert.Equal(8, original.Count);
        await db.Database.ExecuteSqlAsync($"""
            INSERT INTO users (id, email, normalized_email, user_name, normalized_user_name, client_updated_at,
                is_deleted, email_confirmed, phone_number_confirmed, two_factor_enabled, lockout_enabled, access_failed_count)
            VALUES ({owner}, {email}, {normalized}, {email}, {normalized}, {DateTime.UnixEpoch}, false, false, false, false, false, 0)
            """);
        // Insert with the historical column list before the exclusion setting exists.
        await db.Database.ExecuteSqlAsync($"""
            INSERT INTO wallets (id, owner_id, name, type, currency, client_updated_at, is_deleted)
            VALUES ({wallet.Id}, {owner}, {wallet.Name}, {wallet.Type}, {wallet.Currency}, {wallet.ClientUpdatedAt}, false)
            """);
        // Use the historical column list. The current model includes the later transfer_fee_id.
        var entryId = Guid.CreateVersion7();
        await db.Database.ExecuteSqlAsync($"""
            INSERT INTO transactions (id, owner_id, wallet_id, category_id, amount_minor, occurred_at, local_date,
                include_in_reports, created_by, last_edited_by, client_updated_at, is_deleted)
            VALUES ({entryId}, {owner}, {wallet.Id}, {original[0].Id}, 100000, {DateTime.UnixEpoch}, DATE '1970-01-01',
                false, {owner}, {owner}, {DateTime.UnixEpoch}, false)
            """);
        db.ChangeTracker.Clear();

        await setup.Database.MigrateAsync("20261222031058_AuthenticationSessions");
        Assert.Equal(8, await setup.Database.SqlQueryRaw<int>("SELECT count(*)::int AS \"Value\" FROM categories").SingleAsync());
        await setup.Database.MigrateAsync(CoreMigrationFixture.PreviousSchema);
        Assert.Equal(original, await db.Categories.OrderBy(c => c.SystemKey)
            .Select(c => new { c.Id, c.SystemKey, c.UpdatedAt }).ToListAsync());
        setup.AddRange(new[] { ("debt.lend", "outflow"), ("debt.collect", "inflow"), ("debt.borrow", "inflow"), ("debt.repay", "outflow") }
            .Select(debt => new Category
            {
                Type = "debt",
                SystemKey = debt.Item1,
                DebtDirection = debt.Item2,
                ClientUpdatedAt = DateTime.UnixEpoch
            }));
        await setup.SaveChangesAsync();
        setup.ChangeTracker.Clear();
        var legacyCatalog = await db.Categories.OrderBy(c => c.SystemKey)
            .Select(c => new { c.Id, c.SystemKey, c.UpdatedAt, c.DebtDirection }).ToListAsync();
        Assert.Equal(12, legacyCatalog.Count);
        var legacyIds = legacyCatalog.Select(c => c.Id).ToArray();

        var before = DateTimeOffset.FromUnixTimeSeconds(DateTimeOffset.UtcNow.ToUnixTimeSeconds());
        RefreshSession OldSession(string hash, int days) => new()
        {
            UserId = owner,
            TokenHash = hash,
            SecurityStamp = "legacy",
            ExpiresAt = before.AddDays(days)
        };
        setup.AddRange(OldSession("short", 2), OldSession("long", 90), OldSession("expired", -1));
        await setup.SaveChangesAsync();

        setup.Database.Migrate();
        await setup.Database.MigrateAsync();
        Assert.Empty(await setup.Database.GetPendingMigrationsAsync());
        var expiry = await db.RefreshSessions.ToDictionaryAsync(s => s.TokenHash, s => s.ExpiresAt);
        Assert.Equal(before.AddDays(-1), expiry["expired"]);
        Assert.Equal(before.AddDays(2), expiry["short"]);
        Assert.InRange(expiry["long"], before.AddDays(30), DateTimeOffset.UtcNow.AddDays(30));
        Assert.Equal(82, await db.Categories.CountAsync());
        Assert.Equal(legacyCatalog, await db.Categories.Where(c => legacyIds.Contains(c.Id)).OrderBy(c => c.SystemKey)
            .Select(c => new { c.Id, c.SystemKey, c.UpdatedAt, c.DebtDirection }).ToListAsync());
        var saved = await db.Transactions.SingleAsync();
        Assert.Equal(entryId, saved.Id);
        Assert.Equal(original[0].Id, saved.CategoryId);
        Assert.Equal(100_000, saved.AmountMinor);
        Assert.Null(saved.TransferFeeId);
        Assert.False(saved.IncludeInReports);
        Assert.True(saved.ReportFlagOverridden);
        Assert.False((await db.Wallets.SingleAsync(w => w.Id == wallet.Id)).ExcludeFromTotal);
        Assert.Null((await db.Users.SingleAsync(u => u.Id == owner)).CategoryOrder);

        var downgrade = await Assert.ThrowsAsync<PostgresException>(() =>
            setup.Database.MigrateAsync(CoreMigrationFixture.PreviousSchema));
        Assert.Equal("ck_categories_system_scope", downgrade.ConstraintName);
        Assert.Equal(82, await db.Categories.CountAsync());
    }
}
