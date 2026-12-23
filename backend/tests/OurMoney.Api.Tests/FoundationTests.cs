using System.Net;
using System.Net.Http.Json;
using System.Security.Claims;
using System.Text;
using System.Text.Json;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Npgsql;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class FoundationTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    private const string Password = "a long test passphrase";
    private const string Signup = "/api/v1/auth/signup";
    private const string Login = "/api/v1/auth/login";

    [Theory]
    [InlineData(Signup, "{}", "email")]
    [InlineData(Signup, """{"email":"invalid"}""", "email")]
    [InlineData("/api/v1/auth/verify-email", """{"password":"short"}""", "token", "password")]
    [InlineData(Login, """{"email":null,"password":null}""", "email", "password")]
    [InlineData(Login, """{"email":"person <me@example.com>","password":"test"}""", "email")]
    [InlineData(Login, """{"email":"me@example.com","password":""}""", "password")]
    public async Task InvalidModelsReturnFieldErrors(string route, string body, params string[] fields)
    {
        using var client = api.Factory.CreateClient();
        using var content = new StringContent(body, Encoding.UTF8, "application/json");
        using var response = await client.PostAsync(route, content);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("application/problem+json", response.Content.Headers.ContentType?.MediaType);
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal(400, problem.GetProperty("status").GetInt32());
        foreach (var field in fields)
        {
            Assert.NotEmpty(problem.GetProperty("errors").GetProperty(field).EnumerateArray());
        }
    }

    [Fact]
    public async Task MalformedJsonReturnsValidationProblem()
    {
        using var client = api.Factory.CreateClient();
        using var content = new StringContent("{", Encoding.UTF8, "application/json");
        using var response = await client.PostAsync(Login, content);
        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        var problem = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.NotEmpty(problem.GetProperty("errors").EnumerateObject());
    }

    [Fact]
    public void AddingEntitiesGeneratesUuidV7BeforeInsertAndPreservesClientKeys()
    {
        using var db = api.OpenDatabase();
        var user = new User { ClientUpdatedAt = DateTime.UtcNow };
        db.Users.Add(user);
        Assert.Equal(7, user.Id.Version);

        var category = new Category
        {
            OwnerId = user.Id,
            ClientUpdatedAt = DateTime.UtcNow,
            Type = "expense",
            Name = "Lunch"
        };
        var clientId = Guid.CreateVersion7();
        var wallet = NewWallet(user.Id, clientId);
        db.AddRange(category, wallet);

        Assert.Equal(7, category.Id.Version);
        Assert.NotEqual(user.Id, category.Id);
        Assert.Equal(clientId, wallet.Id);
    }

    [Fact]
    public async Task SignUpAndLoginMatchNormalizedEmail()
    {
        const string email = "Test@Example.com";
        var session = await RegisterAsync(email);
        using var client = api.Factory.CreateClient();
        var credentials = new { email = " test@example.com ", password = Password };
        using var duplicate = await client.PostAsJsonAsync(Signup, new { credentials.email });
        Assert.Equal(HttpStatusCode.Conflict, duplicate.StatusCode);
        Assert.Equal("application/problem+json", duplicate.Content.Headers.ContentType?.MediaType);
        using var login = await client.PostAsJsonAsync(Login, credentials);
        Assert.Equal(HttpStatusCode.OK, login.StatusCode);
        var signedIn = await login.Content.ReadFromJsonAsync<Session>();
        Assert.Equal(session.UserId, signedIn!.UserId);
        Assert.True((await AuthenticateAsync(signedIn.AccessToken)).Succeeded);

        await using var db = api.OpenDatabase();
        var user = await db.Users.SingleAsync(u => u.Id == session.UserId);
        Assert.NotEqual(Password, user.PasswordHash);
        Assert.Equal(email, user.Email);
        Assert.Equal(email, user.UserName);
        Assert.Equal(email.ToUpperInvariant(), user.NormalizedEmail);
        Assert.False(string.IsNullOrEmpty(user.SecurityStamp));
        Assert.Equal(7, user.Id.Version);
        Assert.NotEqual(default, user.UpdatedAt);
    }

    [Fact]
    public async Task OnlyDomainTablesHaveOwnerIdsAndOnlyCategoriesAllowNull()
    {
        await using var db = api.OpenDatabase();
        var owners = await db.Database.SqlQueryRaw<string>("""
            SELECT table_name || ':' || is_nullable AS "Value"
            FROM information_schema.columns
            WHERE table_schema = current_schema() AND column_name = 'owner_id'
            ORDER BY table_name
            """).ToListAsync();

        Assert.Equal(["categories:YES", "category_wallets:NO", "events:NO", "participants:NO", "transactions:NO", "user_category_settings:NO", "wallets:NO"], owners);
    }

    [Fact]
    public async Task UserQueriesFindLiveAccountsRegardlessOfCurrentOwner()
    {
        const string email = "lookup@example.com";
        var account = await RegisterAsync(email);
        var other = await RegisterAsync();
        await using var otherContext = api.OpenDatabase(other.UserId);
        Assert.True(await otherContext.Users.AnyAsync(u => u.Id == account.UserId));

        using var scope = api.Factory.Services.CreateScope();
        var users = scope.ServiceProvider.GetRequiredService<UserManager<User>>();
        Assert.Equal(account.UserId, (await users.FindByEmailAsync(email))?.Id);
        Assert.Equal(account.UserId, (await users.FindByNameAsync(email))?.Id);

        await using var db = api.OpenDatabase(account.UserId);
        var user = await db.Users.SingleAsync(u => u.Id == account.UserId);
        user.IsDeleted = true;
        await db.SaveChangesAsync();
        Assert.False(await otherContext.Users.AnyAsync(u => u.Id == account.UserId));
        Assert.Null(await users.FindByEmailAsync(email));
        Assert.Null(await users.FindByNameAsync(email));
    }

    [Fact]
    public async Task SystemCategoriesAreSeededOnceAndSharedBySignedInUsers()
    {
        await using var setup = api.OpenDatabase();
        Assert.Empty(await setup.Categories.ToListAsync());
        var categories = await setup.Categories.IgnoreQueryFilters(["Owner"])
            .Where(c => c.SystemKey != null).OrderBy(c => c.SystemKey).ToListAsync();
        Assert.Equal(69, categories.Count(c => c.Type == "expense"));
        Assert.Equal(9, categories.Count(c => c.Type == "income"));
        Assert.Equal(4, categories.Count(c => c.Type == "debt"));
        Assert.Equal(54, categories.Count(c => c.ParentId is not null));
        var byKey = categories.ToDictionary(c => c.SystemKey!);
        Assert.Contains("expense.transport.vehicle_wash", byKey.Keys);
        Assert.Contains("expense.bills_and_utilities.house_rental", byKey.Keys);
        Assert.Contains("income.side_work", byKey.Keys);
        Assert.All(categories, category =>
        {
            Assert.Null(category.OwnerId);
            Assert.Null(category.Name);
            Assert.StartsWith(category.Type + ".", category.SystemKey);
            var segments = category.SystemKey!.Split('.');
            if (segments.Length == 3)
            {
                Assert.Equal("expense", category.Type);
                var parent = byKey[string.Join('.', segments[..2])];
                Assert.Equal(parent.Id, category.ParentId);
                Assert.Null(parent.ParentId);
            }
            else
            {
                Assert.Equal(2, segments.Length);
                Assert.Null(category.ParentId);
            }
            Assert.Equal(category.SystemKey switch
            {
                "debt.borrow" or "debt.collect" => "inflow",
                "debt.lend" or "debt.repay" => "outflow",
                _ => null
            }, category.DebtDirection);
            Assert.True(category.AppliesToAllWallets);
            Assert.False(category.IsDeleted);
            Assert.Equal(7, category.Id.Version);
            Assert.NotEqual(default, category.UpdatedAt);
        });

        var ids = categories.Select(c => c.Id).ToArray();
        foreach (var owner in new[] { (await RegisterAsync()).UserId, (await RegisterAsync()).UserId })
        {
            await using var db = api.OpenDatabase(owner);
            Assert.Equal(ids, await db.Categories.OrderBy(c => c.SystemKey).Select(c => c.Id).ToArrayAsync());
            var wallet = NewWallet(owner);
            db.AddRange(wallet, NewTransaction(owner, wallet.Id, ids[0]));
            await db.SaveChangesAsync();
            db.ChangeTracker.Clear();
            Assert.Equal(ids[0], (await db.Transactions.Include(t => t.Category).SingleAsync()).Category.Id);
        }

        // Re-running either migration path must preserve the referenced IDs.
        setup.Database.Migrate();
        await setup.Database.MigrateAsync();
        Assert.Equal(ids, await setup.Categories.IgnoreQueryFilters(["Owner"])
            .Where(c => c.SystemKey != null).OrderBy(c => c.SystemKey).Select(c => c.Id).ToArrayAsync());
    }

    [Fact]
    public async Task OnlyTheSeederCanCreateSystemCategoriesAndUsersCannotChangeThem()
    {
        var owner = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        var category = await db.Categories.SingleAsync(c => c.SystemKey == "expense.other");
        category.ClientUpdatedAt = DateTime.UnixEpoch;
        await Assert.ThrowsAsync<InvalidOperationException>(() => db.SaveChangesAsync());
        db.ChangeTracker.Clear();

        db.Categories.Remove(category);
        Assert.Throws<InvalidOperationException>(() => db.SaveChanges());
        db.ChangeTracker.Clear();

        db.Categories.Add(new Category
        {
            OwnerId = null,
            SystemKey = "expense.forged",
            Type = "expense",
            ClientUpdatedAt = DateTime.UtcNow
        });
        await Assert.ThrowsAsync<InvalidOperationException>(() => db.SaveChangesAsync());
    }

    [Fact]
    public async Task PrivateCategoriesStayPrivateAndSoftDeletionDoesNotAffectTheCatalog()
    {
        var owner = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        var category = new Category
        {
            OwnerId = owner,
            Name = "Lunch",
            Type = "expense",
            ClientUpdatedAt = DateTime.UtcNow
        };
        db.Categories.Add(category);
        await db.SaveChangesAsync();
        Assert.Equal(83, await db.Categories.CountAsync());
        category.Name = "Dinner";
        await db.SaveChangesAsync();
        category.IsDeleted = true;
        await db.SaveChangesAsync();
        Assert.Equal(82, await db.Categories.CountAsync());
        Assert.False(await db.Categories.AnyAsync(c => c.Id == category.Id));
        Assert.Equal("Dinner", await db.Categories.IgnoreQueryFilters(["Live"])
            .Where(c => c.Id == category.Id).Select(c => c.Name).SingleAsync());

        var wallet = NewWallet(owner);
        db.AddRange(wallet, NewTransaction(owner, wallet.Id, category.Id));
        await Assert.ThrowsAsync<CategoryReferenceException>(() => db.SaveChangesAsync());
    }

    [Theory]
    [InlineData(false, false)]
    [InlineData(true, false)]
    [InlineData(true, true)]
    public async Task CannotDeleteCategoryWithLiveTransactions(bool saveAsync, bool trackTransaction)
    {
        var (owner, categoryId) = await CreateCategorizedTransactionAsync();
        await using var db = api.OpenDatabase(owner);
        var category = await db.Categories.SingleAsync(c => c.Id == categoryId);
        Assert.Empty(db.Transactions.Local);
        if (trackTransaction)
        {
            var transaction = await db.Transactions.SingleAsync();
            Assert.Equal(EntityState.Unchanged, db.Entry(transaction).State);
        }

        category.IsDeleted = true;
        if (saveAsync)
        {
            await Assert.ThrowsAsync<CategoryReferenceException>(() => db.SaveChangesAsync());
        }
        else
        {
            Assert.Throws<CategoryReferenceException>(() => db.SaveChanges());
        }

        Assert.Equal(categoryId, (await db.Transactions.AsNoTracking().Include(t => t.Category).SingleAsync()).Category.Id);
    }

    [Fact]
    public async Task TransactionsHiddenByWalletDeletionStillPreventCategoryDeletion()
    {
        var (owner, categoryId) = await CreateCategorizedTransactionAsync();
        await using var db = api.OpenDatabase(owner);
        await db.Wallets.ExecuteUpdateAsync(setters => setters.SetProperty(w => w.IsDeleted, true));
        var categories = db.Categories.Where(c => c.Id == categoryId);
        var category = await categories.SingleAsync();
        category.IsDeleted = true;
        await Assert.ThrowsAsync<CategoryReferenceException>(() => db.SaveChangesAsync());

        var deletion = await Assert.ThrowsAsync<PostgresException>(() => categories
            .ExecuteUpdateAsync(setters => setters.SetProperty(c => c.IsDeleted, true)));
        Assert.Equal(PostgresErrorCodes.ForeignKeyViolation, deletion.SqlState);
    }

    [Fact]
    public async Task DatabaseRejectsTransactionIfCategoryIsDeletedAfterValidation()
    {
        var (owner, categoryId) = await CreateCategorizedTransactionAsync();
        await using var db = api.OpenDatabase(owner);
        var previous = await db.Transactions.SingleAsync();
        previous.IsDeleted = true;
        await db.SaveChangesAsync();

        using var other = api.OpenDatabase(owner);
        var category = await other.Categories.SingleAsync(c => c.Id == categoryId);
        category.IsDeleted = true;
        // EF raises SavingChanges after our category check and before the INSERT.
        db.SavingChanges += (_, _) => other.SaveChanges();
        db.Transactions.Add(NewTransaction(owner, previous.WalletId, categoryId));
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.ForeignKeyViolation);

        Assert.False(await other.Categories.AnyAsync(c => c.Id == categoryId));
        var deleted = other.Transactions.IgnoreQueryFilters(["Live"]);
        var transaction = await deleted.SingleAsync();
        transaction.IsDeleted = false;
        await Assert.ThrowsAsync<CategoryReferenceException>(() => other.SaveChangesAsync());
        var restore = await Assert.ThrowsAsync<PostgresException>(() => deleted
            .ExecuteUpdateAsync(setters => setters.SetProperty(t => t.IsDeleted, false)));
        Assert.Equal(PostgresErrorCodes.ForeignKeyViolation, restore.SqlState);
    }

    [Fact]
    public async Task DatabaseRejectsSystemCategoryUpdatesDeletesAndDuplicateKeys()
    {
        var owner = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        var shared = db.Categories.Where(c => c.SystemKey == "income.other");
        var edit = await Assert.ThrowsAsync<PostgresException>(() =>
            shared.ExecuteUpdateAsync(setters => setters.SetProperty(c => c.ClientUpdatedAt, DateTime.UnixEpoch)));
        Assert.Equal(PostgresErrorCodes.CheckViolation, edit.SqlState);
        var delete = await Assert.ThrowsAsync<PostgresException>(() => shared.ExecuteDeleteAsync());
        Assert.Equal(PostgresErrorCodes.CheckViolation, delete.SqlState);
        var duplicate = await Assert.ThrowsAsync<PostgresException>(() => db.Database.ExecuteSqlRawAsync("""
            INSERT INTO categories (id, type, system_key, client_updated_at, is_deleted)
            VALUES (uuidv7(), 'income', 'income.other', clock_timestamp(), false)
            """));
        Assert.Equal(PostgresErrorCodes.UniqueViolation, duplicate.SqlState);

        var missingOwner = await Assert.ThrowsAsync<PostgresException>(() => db.Database.ExecuteSqlRawAsync("""
            INSERT INTO categories (id, type, name, client_updated_at, is_deleted)
            VALUES (uuidv7(), 'expense', 'Private', clock_timestamp(), false)
            """));
        Assert.Equal(PostgresErrorCodes.CheckViolation, missingOwner.SqlState);
        db.Categories.Add(new Category
        {
            OwnerId = owner,
            Type = "income",
            SystemKey = "income.forged",
            ClientUpdatedAt = DateTime.UtcNow
        });
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.CheckViolation);
    }

    [Fact]
    public async Task LoginUpgradesAnOutdatedPasswordHashOnlyAfterSuccessfulVerification()
    {
        const string email = "upgrade@example.com";
        var session = await RegisterAsync(email);
        await using var db = api.OpenDatabase(session.UserId);
        var user = await db.Users.SingleAsync(u => u.Id == session.UserId);
        var previous = new PasswordHasher<string>(Options.Create(new PasswordHasherOptions { IterationCount = 100_000 }));
        var oldHash = previous.HashPassword(user.NormalizedEmail!, Password);
        user.PasswordHash = oldHash;
        await db.SaveChangesAsync();

        using var client = api.Factory.CreateClient();
        using var wrong = await client.PostAsJsonAsync(Login, new { email, password = "wrong" });
        Assert.Equal(HttpStatusCode.Unauthorized, wrong.StatusCode);
        await db.Entry(user).ReloadAsync();
        Assert.Equal(oldHash, user.PasswordHash);

        using var valid = await client.PostAsJsonAsync(Login, new { email, password = Password });
        Assert.Equal(HttpStatusCode.OK, valid.StatusCode);
        await db.Entry(user).ReloadAsync();
        using var scope = api.Factory.Services.CreateScope();
        var current = scope.ServiceProvider.GetRequiredService<IPasswordHasher<User>>();
        Assert.Equal(PasswordVerificationResult.Success,
            current.VerifyHashedPassword(user, user.PasswordHash!, Password));
    }

    [Fact]
    public async Task AccessTokenIdentifiesOwnerAndExpiresAfterThirtyMinutes()
    {
        var session = await RegisterAsync();
        Assert.Equal("Bearer", session.TokenType);
        Assert.Equal(1800, session.ExpiresIn);
        var result = await AuthenticateAsync(session.AccessToken);
        Assert.Equal(session.UserId.ToString(), result.Principal?.FindFirstValue(ClaimTypes.NameIdentifier));
        Assert.False((await AuthenticateAsync("bad" + session.AccessToken)).Succeeded);

        var now = api.Clock.Now;
        try
        {
            // Issue in the past so the JWT middleware checks expiry with its own system clock.
            api.Clock.Now = now.AddMinutes(-31);
            var expired = await RegisterAsync();
            Assert.False((await AuthenticateAsync(expired.AccessToken)).Succeeded);
        }
        finally
        {
            api.Clock.Now = now;
        }
    }

    [Fact]
    public async Task InvalidCredentialsAndDeletedAccountsCannotSignIn()
    {
        using var client = api.Factory.CreateClient();
        const string email = "inactive@example.com";
        using var invalid = await client.PostAsJsonAsync(Signup, new { email, password = "short" });
        Assert.Equal(HttpStatusCode.BadRequest, invalid.StatusCode);
        var session = await RegisterAsync(email);
        using var wrong = await client.PostAsJsonAsync(Login, new { email, password = "wrong" });
        using var unknown = await client.PostAsJsonAsync(Login, new { email = "missing@example.com", password = Password });
        Assert.Equal(HttpStatusCode.Unauthorized, wrong.StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized, unknown.StatusCode);
        Assert.Equal("application/problem+json", wrong.Content.Headers.ContentType?.MediaType);

        await using var db = api.OpenDatabase(session.UserId);
        var user = await db.Users.SingleAsync(u => u.Id == session.UserId);
        user.IsDeleted = true;
        await db.SaveChangesAsync();
        using var deleted = await client.PostAsJsonAsync(Login, new { email, password = Password });
        Assert.Equal(HttpStatusCode.Unauthorized, deleted.StatusCode);
    }

    [Fact]
    public async Task DatabaseSetsTimestampsAndWalletDeletionHidesButPreservesTransactions()
    {
        var owner = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        var wallet = NewWallet(owner);
        var category = new Category
        {
            Id = Guid.CreateVersion7(),
            OwnerId = owner,
            ClientUpdatedAt = DateTime.UnixEpoch,
            Type = "expense",
            Name = "Lunch"
        };
        var transaction = NewTransaction(owner, wallet.Id, category.Id);
        db.AddRange(wallet, category, transaction);
        await db.SaveChangesAsync();
        var inserted = transaction.UpdatedAt;
        Assert.True(inserted > transaction.ClientUpdatedAt);
        Assert.True(wallet.UpdatedAt > wallet.ClientUpdatedAt);
        Assert.True(category.UpdatedAt > category.ClientUpdatedAt);

        transaction.Note = "Changed";
        await db.SaveChangesAsync();
        Assert.True(transaction.UpdatedAt > inserted);
        db.ChangeTracker.Clear();
        var saved = await db.Transactions.SingleAsync();
        Assert.Equal(4_000_000_001L, saved.AmountMinor);
        Assert.Equal(new DateOnly(2026, 12, 1), saved.LocalDate);
        Assert.Equal(new DateTime(2026, 11, 30, 18, 0, 0, DateTimeKind.Utc), saved.OccurredAt);
        Assert.Equal(DateTimeKind.Utc, saved.OccurredAt.Kind);

        var storedWallet = await db.Wallets.SingleAsync(w => w.Id == wallet.Id);
        storedWallet.IsDeleted = true;
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();
        Assert.Equal("Leather Wallet", (await db.Wallets.SingleAsync()).Name);
        Assert.Empty(await db.Transactions.ToListAsync());
        var preserved = await db.Transactions.IgnoreQueryFilters(["VisibleWallet"]).SingleAsync();
        Assert.Equal("Changed", preserved.Note);
        Assert.False(preserved.IsDeleted);
        Assert.Equal("Cash", (await db.Wallets.IgnoreQueryFilters(["Live"]).SingleAsync(w => w.Id == wallet.Id)).Name);
    }

    [Fact]
    public async Task OwnersCannotSeeOrReferenceAnotherAccountsDomainRows()
    {
        var alice = (await RegisterAsync()).UserId;
        var bob = (await RegisterAsync()).UserId;
        await using var first = api.OpenDatabase(alice);
        await using var second = api.OpenDatabase(bob);
        await using var anonymous = api.OpenDatabase();
        var wallet = NewWallet(alice);
        var category = new Category
        {
            OwnerId = alice,
            Name = "Private",
            Type = "expense",
            ClientUpdatedAt = DateTime.UtcNow
        };
        first.Categories.Add(category);
        var categoryId = category.Id;
        first.AddRange(wallet, NewTransaction(alice, wallet.Id, categoryId));
        await first.SaveChangesAsync();

        Assert.Empty(await anonymous.Wallets.ToListAsync());
        Assert.Empty(await anonymous.Transactions.ToListAsync());
        Assert.Empty(await anonymous.Categories.ToListAsync());
        Assert.Equal(bob, (await second.Wallets.SingleAsync()).OwnerId);
        Assert.Empty(await second.Transactions.ToListAsync());
        Assert.False(await second.Categories.AnyAsync(c => c.Id == categoryId));

        var otherWallet = NewWallet(bob);
        second.Wallets.Add(otherWallet);
        await second.SaveChangesAsync();
        var otherCategoryId = await second.Categories.Where(c => c.SystemKey == "expense.other").Select(c => c.Id).SingleAsync();
        second.Transactions.Add(NewTransaction(bob, wallet.Id, otherCategoryId));
        await AssertDatabaseErrorAsync(second, PostgresErrorCodes.ForeignKeyViolation);
        second.ChangeTracker.Clear();
        second.Transactions.Add(NewTransaction(bob, otherWallet.Id, categoryId));
        await Assert.ThrowsAsync<CategoryReferenceException>(() => second.SaveChangesAsync());
        second.ChangeTracker.Clear();

        second.Transactions.Add(NewTransaction(bob, otherWallet.Id, otherCategoryId));
        await second.SaveChangesAsync();
        var change = await Assert.ThrowsAsync<PostgresException>(() => second.Transactions
            .ExecuteUpdateAsync(setters => setters.SetProperty(t => t.CategoryId, categoryId)));
        Assert.Equal(PostgresErrorCodes.ForeignKeyViolation, change.SqlState);
    }

    [Fact]
    public async Task DatabaseRejectsNonV7IdsAndNonpositiveAmounts()
    {
        var owner = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        db.Wallets.Add(NewWallet(owner, Guid.NewGuid()));
        await AssertDatabaseErrorAsync(db, PostgresErrorCodes.CheckViolation);
        db.ChangeTracker.Clear();

        var wallet = NewWallet(owner);
        var categoryId = await db.Categories.Select(c => c.Id).FirstAsync();
        db.Wallets.Add(wallet);
        await db.SaveChangesAsync();
        foreach (var amount in new[] { 0, -1 })
        {
            var transaction = NewTransaction(owner, wallet.Id, categoryId);
            transaction.AmountMinor = amount;
            db.Transactions.Add(transaction);
            await AssertDatabaseErrorAsync(db, PostgresErrorCodes.CheckViolation);
            db.ChangeTracker.Clear();
        }
    }

    private async Task<(Guid Owner, Guid CategoryId)> CreateCategorizedTransactionAsync()
    {
        var owner = (await RegisterAsync()).UserId;
        await using var db = api.OpenDatabase(owner);
        var wallet = NewWallet(owner);
        var category = new Category
        {
            Id = Guid.CreateVersion7(),
            OwnerId = owner,
            Name = "Lunch",
            Type = "expense",
            ClientUpdatedAt = DateTime.UnixEpoch
        };
        db.AddRange(wallet, category, NewTransaction(owner, wallet.Id, category.Id));
        await db.SaveChangesAsync();
        return (owner, category.Id);
    }

    private static Wallet NewWallet(Guid owner, Guid? id = null) => new()
    {
        Id = id ?? Guid.CreateVersion7(),
        OwnerId = owner,
        ClientUpdatedAt = DateTime.UnixEpoch,
        Name = "Cash",
        Currency = "VND"
    };

    private static Transaction NewTransaction(Guid owner, Guid wallet, Guid category) => new()
    {
        Id = Guid.CreateVersion7(),
        OwnerId = owner,
        ClientUpdatedAt = DateTime.UnixEpoch,
        WalletId = wallet,
        CategoryId = category,
        CreatedBy = owner,
        LastEditedBy = owner,
        AmountMinor = 4_000_000_001L,
        LocalDate = new DateOnly(2026, 12, 1),
        OccurredAt = new DateTime(2026, 11, 30, 18, 0, 0, DateTimeKind.Utc)
    };

    private async Task<AuthenticateResult> AuthenticateAsync(string token)
    {
        using var scope = api.Factory.Services.CreateScope();
        var context = new DefaultHttpContext { RequestServices = scope.ServiceProvider };
        context.Request.Headers.Authorization = $"Bearer {token}";
        return await context.AuthenticateAsync();
    }

    private async Task<Session> RegisterAsync(string? email = null)
    {
        using var client = api.Factory.CreateClient();
        var request = new { email = email ?? $"{Guid.NewGuid():N}@example.com", password = Password };
        using var response = await client.PostAsJsonAsync(Signup, new { request.email });
        Assert.Equal(HttpStatusCode.NoContent, response.StatusCode);
        Assert.True(response.Headers.CacheControl?.NoStore);
        Assert.DoesNotContain("refreshToken", await response.Content.ReadAsStringAsync());
        await api.Mail.ConfirmAsync(client, request.email, Password);
        using var login = await client.PostAsJsonAsync(Login, request);
        login.EnsureSuccessStatusCode();
        return (await login.Content.ReadFromJsonAsync<Session>())!;
    }

    private static async Task AssertDatabaseErrorAsync(MoneyDbContext db, string sqlState)
    {
        var failure = await Assert.ThrowsAsync<DbUpdateException>(() => db.SaveChangesAsync());
        Assert.Equal(sqlState, Assert.IsType<PostgresException>(failure.InnerException).SqlState);
    }

    private sealed record Session(Guid UserId, string TokenType, string AccessToken, int ExpiresIn);
}
