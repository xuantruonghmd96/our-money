using Microsoft.EntityFrameworkCore;
using Npgsql;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class FoundationTests
{
    [Fact]
    public async Task NewRowsUseOwnerAndLiveFiltersAndDatabaseTimestamps()
    {
        var (owner, categoryId) = await CreateCategorizedTransactionAsync();
        var other = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        var transaction = await db.Transactions.SingleAsync();
        var category = await db.Categories.SingleAsync(c => c.Id == categoryId);
        category.AppliesToAllWallets = false;
        var assignment = Assignment(owner, categoryId, transaction.WalletId);
        var trip = new Event
        {
            Id = Guid.CreateVersion7(),
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch,
            Name = "Trip",
            Icon = "plane",
            Note = "Summer",
            StartDate = new DateOnly(2026, 6, 1)
        };
        var person = new Participant
        {
            Id = Guid.CreateVersion7(),
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch,
            Name = "Minh",
            Avatar = "person"
        };
        transaction.EventId = trip.Id;
        transaction.ParticipantId = person.Id;
        var preference = new UserCategorySetting
        {
            OwnerId = owner,
            CategoryId = categoryId,
            ClientUpdatedAt = DateTime.UnixEpoch,
            HiddenFromCreation = true
        };
        OwnedRow[] rows = [assignment, preference, trip, person];
        db.AddRange(rows);
        await db.SaveChangesAsync();
        var inserted = rows.ToDictionary(row => row.Id, row => row.UpdatedAt);
        Assert.All(rows, row =>
        {
            Assert.Equal(7, row.Id.Version);
            Assert.True(row.UpdatedAt > row.ClientUpdatedAt);
        });

        foreach (var account in new Guid?[] { null, other })
        {
            await using var hidden = api.OpenDatabase(account);
            Assert.False(await hidden.Events.AnyAsync());
            Assert.False(await hidden.Participants.AnyAsync());
            Assert.False(await hidden.CategoryWallets.AnyAsync());
            Assert.False(await hidden.UserCategorySettings.AnyAsync());
        }

        Assert.Equal(trip.Id, await db.Events.Select(e => e.Id).SingleAsync());
        Assert.Equal(person.Id, await db.Participants.Select(p => p.Id).SingleAsync());
        Assert.Equal(assignment.Id, await db.CategoryWallets.Select(a => a.Id).SingleAsync());
        var duplicate = Assignment(owner, categoryId, transaction.WalletId);
        db.Add(duplicate);
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.UniqueViolation);
        db.Entry(duplicate).State = EntityState.Detached;

        foreach (var row in rows)
        {
            row.IsDeleted = true;
        }
        await db.SaveChangesAsync();
        Assert.All(rows, row => Assert.True(row.UpdatedAt > inserted[row.Id]));
        db.ChangeTracker.Clear();
        Assert.False(await db.Events.AnyAsync());
        Assert.False(await db.Participants.AnyAsync());
        Assert.False(await db.CategoryWallets.AnyAsync());
        Assert.False(await db.UserCategorySettings.AnyAsync());
        Assert.Equal("Summer", (await db.Events.IgnoreQueryFilters(["Live"]).SingleAsync()).Note);
        Assert.Equal("Minh", (await db.Participants.IgnoreQueryFilters(["Live"]).SingleAsync()).Name);
        var saved = await db.Transactions.SingleAsync();
        Assert.Equal(trip.Id, saved.EventId);
        Assert.Equal(person.Id, saved.ParticipantId);
        db.Add(duplicate);
        await db.SaveChangesAsync();
        Assert.Equal(2, await db.CategoryWallets.IgnoreQueryFilters(["Live"]).CountAsync());
    }

    [Fact]
    public async Task DatabaseRejectsCrossAccountReferences()
    {
        var (alice, categoryId) = await CreateCategorizedTransactionAsync();
        var (bob, otherCategoryId) = await CreateCategorizedTransactionAsync();
        await using var first = api.OpenDatabase(alice);
        var trip = new Event { OwnerId = alice, ClientUpdatedAt = DateTime.UnixEpoch, Name = "Trip", Icon = "plane" };
        var person = new Participant { OwnerId = alice, ClientUpdatedAt = DateTime.UnixEpoch, Name = "Minh" };
        first.AddRange(trip, person);
        await first.SaveChangesAsync();
        var foreign = await first.Transactions.SingleAsync();
        await using var second = api.OpenDatabase(bob);
        var local = await second.Transactions.SingleAsync();

        async Task RejectAsync(Func<Task<int>> write)
        {
            var failure = await Assert.ThrowsAsync<PostgresException>(write);
            Assert.Equal(PostgresErrorCodes.ForeignKeyViolation, failure.SqlState);
        }

        await RejectAsync(() => second.Transactions.ExecuteUpdateAsync(s => s.SetProperty(t => t.EventId, trip.Id)));
        await RejectAsync(() => second.Transactions.ExecuteUpdateAsync(s => s.SetProperty(t => t.ParticipantId, person.Id)));
        await RejectAsync(() => second.Transactions.ExecuteUpdateAsync(s => s.SetProperty(t => t.TransferDestinationId, foreign.Id)));
        await RejectAsync(() => second.Categories.Where(c => c.Id == otherCategoryId)
            .ExecuteUpdateAsync(s => s.SetProperty(c => c.ParentId, categoryId)));
        second.Add(new UserCategorySetting { OwnerId = bob, CategoryId = categoryId, ClientUpdatedAt = DateTime.UnixEpoch });
        await AssertDatabaseErrorAsync(second, PostgresErrorCodes.ForeignKeyViolation);
        second.ChangeTracker.Clear();
        second.Add(Assignment(bob, categoryId, local.WalletId));
        await AssertDatabaseErrorAsync(second, PostgresErrorCodes.ForeignKeyViolation);
        second.ChangeTracker.Clear();
        second.Add(Assignment(bob, otherCategoryId, foreign.WalletId));
        await AssertDatabaseErrorAsync(second, PostgresErrorCodes.ForeignKeyViolation);
    }

    [Fact]
    public async Task CategoriesAllowOnlyTwoLevelsOfTheSameTypeAndNoCustomDebt()
    {
        var (owner, rootId) = await CreateCategorizedTransactionAsync();
        await using var db = api.OpenDatabase(owner);
        Category NewCategory(string type, Guid? parent) => new()
        {
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch,
            Name = "Child",
            Type = type,
            ParentId = parent
        };
        var child = NewCategory("expense", rootId);
        db.Add(child);
        await db.SaveChangesAsync();
        foreach (var invalid in new[] { NewCategory("expense", child.Id), NewCategory("income", rootId) })
        {
            db.ChangeTracker.Clear();
            db.Add(invalid);
            await AssertDatabaseErrorAsync(db, PostgresErrorCodes.ForeignKeyViolation);
        }
        db.ChangeTracker.Clear();
        db.Add(NewCategory("debt", null));
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.CheckViolation);
        var locked = await Assert.ThrowsAsync<PostgresException>(() => db.Categories
            .Where(c => c.SystemKey == "debt.lend").ExecuteUpdateAsync(s => s.SetProperty(c => c.Icon, "edited")));
        Assert.Equal(PostgresErrorCodes.CheckViolation, locked.SqlState);
    }

    [Fact]
    public async Task CreditAndTransferFieldsRoundTripWithoutRounding()
    {
        var owner = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        var user = await db.Users.SingleAsync(u => u.Id == owner);
        Assert.Equal(("VND", DayOfWeek.Monday, "en"), (user.BaseCurrency, user.WeekStartsOn, user.Language));
        user.WeekStartsOn = DayOfWeek.Sunday;
        var cash = NewWallet(owner);
        var card = new Wallet
        {
            Id = Guid.CreateVersion7(),
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch,
            Type = "credit",
            CreditLimitMinor = 9_007_199_254_740_993L,
            Currency = "USD",
            Icon = "card",
            Name = "Visa",
            IsArchived = true
        };
        var keys = await db.Categories.ToDictionaryAsync(c => c.SystemKey!, c => c.Id);
        var sent = NewTransaction(owner, cash.Id, keys["expense.sent_money"]);
        var received = NewTransaction(owner, card.Id, keys["income.received_money"]);
        sent.TransferDestinationId = received.Id;
        sent.TransferRate = 0.0000391234567891m;
        sent.ReportFlagOverridden = true;
        db.AddRange(cash, card, sent, received);
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();
        var saved = await db.Transactions.SingleAsync(t => t.Id == sent.Id);
        Assert.Equal(received.Id, saved.TransferDestinationId);
        Assert.Equal(sent.TransferRate, saved.TransferRate);
        Assert.True(saved.ReportFlagOverridden);
        var credit = await db.Wallets.SingleAsync(w => w.Id == card.Id);
        Assert.Equal(card.CreditLimitMinor, credit.CreditLimitMinor);
        Assert.True(credit.IsArchived);
        Assert.Equal(DayOfWeek.Sunday, (await db.Users.SingleAsync(u => u.Id == owner)).WeekStartsOn);
        saved.TransferRate = 0;
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.CheckViolation);
        db.ChangeTracker.Clear();
        (await db.Wallets.SingleAsync(w => w.Id == cash.Id)).CreditLimitMinor = 10;
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.CheckViolation);
        db.ChangeTracker.Clear();
        db.Add(new Event
        {
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch,
            Name = "Trip",
            Icon = "plane",
            StartDate = new DateOnly(2026, 6, 2),
            EndDate = new DateOnly(2026, 6, 1)
        });
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.CheckViolation);
    }

    private static CategoryWallet Assignment(Guid owner, Guid categoryId, Guid walletId) => new()
    {
        OwnerId = owner,
        ClientUpdatedAt = DateTime.UnixEpoch,
        CategoryId = categoryId,
        WalletId = walletId
    };
}
