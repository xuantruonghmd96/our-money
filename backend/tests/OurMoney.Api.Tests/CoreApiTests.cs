using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Auth;
using OurMoney.Api.Core;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    private const string Wallets = "/api/v1/wallets";
    private const string Categories = "/api/v1/categories";
    private const string Transactions = "/api/v1/transactions";
    private const string Reports = "/api/v1/reports";
    private const string December = "?from=2026-12-01T00:00:00Z&to=2027-01-01T00:00:00Z";
    private const string Monthly = Reports + December;
    private const string Password = "a long test passphrase";

    [Fact]
    public async Task DefaultCatalogRemainsCompatibleAndTransactionsAcceptDebt()
    {
        using var client = await SignInAsync();
        await using var db = api.OpenDatabase();
        var debtId = await db.Categories.IgnoreQueryFilters(["Owner"])
            .Where(c => c.SystemKey == "debt.borrow").Select(c => c.Id).SingleAsync();
        var categories = await client.GetFromJsonAsync<CategoryResponse[]>(Categories);
        Assert.Equal(78, categories!.Length);
        Assert.DoesNotContain(categories, c => c.Type == "debt");
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"{Categories}/{debtId}")).StatusCode);

        var wallet = await CreateWalletAsync(client);
        var debt = Entry(wallet.Id, debtId);
        var borrowed = await CreateAsync<TransactionResponse>(client, Transactions, debt);
        Assert.False(borrowed.IncludeInReports);
        var child = categories.Single(c => c.SystemKey == "expense.bills_and_utilities.house_rental");
        var item = await CreateAsync<TransactionResponse>(client, Transactions, Entry(wallet.Id, child.Id));
        Assert.Equal(child.Id, item.CategoryId);
        (await client.PutAsJsonAsync($"{Transactions}/{item.Id}", debt)).EnsureSuccessStatusCode();
        Assert.False((await client.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{item.Id}"))!.IncludeInReports);
    }

    [Fact]
    public async Task FiveTransactionsMatchSharedReportAndBalanceAfterLogin()
    {
        var path = Path.Combine(AppContext.BaseDirectory, "Reports", "monthly.json");
        var fixture = JsonSerializer.Deserialize<ReportFixture>(await File.ReadAllTextAsync(path), JsonSerializerOptions.Web)!;
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        var wallet = await CreateWalletAsync(client, fixture.Currency);
        Assert.Equal(0, wallet.BalanceMinor);
        var food = await CreateExpenseAsync(client);
        var categories = await client.GetFromJsonAsync<CategoryResponse[]>(Categories);
        var ids = categories!.ToDictionary(c => c.SystemKey ?? c.Name!, c => c.Id);
        Assert.Equal(food.Id, ids["Food"]);

        foreach (var t in fixture.Transactions)
        {
            var created = await CreateAsync<TransactionResponse>(client, Transactions, new
            {
                walletId = wallet.Id,
                categoryId = ids[t.Category],
                t.AmountMinor,
                t.OccurredAt,
                t.LocalDate,
                t.IncludeInReports
            });
            Assert.Equal(7, created.Id.Version);
        }

        using var fresh = await SignInAsync(email, login: true);
        var reloaded = Assert.Single((await fresh.GetFromJsonAsync<WalletResponse[]>(Wallets + "?asOf=2026-12-31"))!, w => w.Id == wallet.Id);
        var expected = fixture.Expected;
        Assert.Equal(expected.BalanceMinor, reloaded.BalanceMinor);
        Assert.Equal(5, reloaded.TransactionCount);
        var entries = await fresh.GetFromJsonAsync<TransactionResponse[]>(Transactions + December);
        Assert.Equal(fixture.Transactions.OrderByDescending(t => t.LocalDate).ThenByDescending(t => t.OccurredAt)
            .Select(t => t.AmountMinor), entries!.Select(t => t.AmountMinor));
        Assert.False(entries![0].IncludeInReports);
        Assert.Equal("income", entries[^1].Type);

        var report = await fresh.GetFromJsonAsync<JsonElement>($"{Monthly}&currency={fixture.Currency}");
        Assert.Equal(fixture.Currency, report.GetProperty("currency").GetString());
        Assert.Equal(fixture.Month, report.GetProperty("from").GetDateTimeOffset().ToString("yyyy-MM"));
        Assert.Equal(new DateTime(2027, 1, 1), report.GetProperty("to").GetDateTimeOffset().Date);
        Assert.Equal(expected.InflowMinor, report.GetProperty("inflowMinor").GetInt64());
        Assert.Equal(expected.OutflowMinor, report.GetProperty("outflowMinor").GetInt64());
        Assert.Equal(expected.NetMinor, report.GetProperty("netMinor").GetInt64());
        var totals = report.GetProperty("categories").EnumerateArray()
            .ToDictionary(c => c.GetProperty("categoryId").GetGuid(), c => c.GetProperty("amountMinor").GetInt64());
        Assert.Equal(expected.Categories.Count, totals.Count);
        foreach (var (category, amount) in expected.Categories)
        {
            Assert.Equal(amount, totals[ids[category]]);
        }
        Assert.Empty(report.GetProperty("omittedCurrencies").EnumerateArray());
        Assert.Empty((await fresh.GetFromJsonAsync<TransactionResponse[]>(Transactions + "?to=2026-12-01T00:00:00Z"))!);
    }

    [Fact]
    public async Task TodayAndFutureSplitAtLocalMidnightAndOnlyFutureUsesTheProjectedBalance()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var food = await CreateExpenseAsync(client);
        var income = await SystemCategoryAsync(client, "income.other");
        await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, food.Id, 10));
        var tomorrow = await CreateAsync<TransactionResponse>(client, Transactions, new
        {
            walletId = cash.Id,
            categoryId = food.Id,
            amountMinor = 20,
            occurredAt = "2026-12-14T18:00:00Z",
            localDate = "2026-12-15"
        });
        var distant = await CreateAsync<TransactionResponse>(client, Transactions, new
        {
            walletId = cash.Id,
            categoryId = income.Id,
            amountMinor = 100,
            occurredAt = "2032-02-29T05:00:00Z",
            localDate = "2032-02-29"
        });
        var excluded = await CreateAsync<TransactionResponse>(client, Transactions, new
        {
            walletId = cash.Id,
            categoryId = food.Id,
            amountMinor = 30,
            includeInReports = false,
            occurredAt = "2027-01-01T05:00:00Z",
            localDate = "2027-01-01"
        });

        var wallet = await client.GetFromJsonAsync<JsonElement>($"{Wallets}/{cash.Id}?asOf=2026-12-14");
        Assert.Equal(-10, wallet.GetProperty("balanceMinor").GetInt64());
        Assert.Equal(40, wallet.GetProperty("projectedBalanceMinor").GetInt64());
        Assert.Equal(4, wallet.GetProperty("transactionCount").GetInt32());
        var next = Assert.Single((await client.GetFromJsonAsync<WalletResponse[]>($"{Wallets}?asOf=2026-12-15"))!, w => w.Id == cash.Id);
        Assert.Equal(-30, next.BalanceMinor);

        const string midnight = "2026-12-15T00:00:00%2B07:00";
        var future = $"?from={midnight}&walletId={cash.Id}";
        var rows = await client.GetFromJsonAsync<TransactionResponse[]>(Transactions + future);
        Assert.Equal(new[] { distant.Id, excluded.Id, tomorrow.Id }, rows!.Select(t => t.Id));
        var past = await client.GetFromJsonAsync<TransactionResponse[]>($"{Transactions}?to={midnight}");
        Assert.Equal(10, Assert.Single(past!).AmountMinor);
        Assert.Equal(4, (await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!.Length);
        var report = await client.GetFromJsonAsync<JsonElement>(Reports + future);
        Assert.Equal(80, report.GetProperty("netMinor").GetInt64());
        Assert.Equal(TimeSpan.FromHours(7), report.GetProperty("from").GetDateTimeOffset().Offset);
        Assert.Equal(JsonValueKind.Null, report.GetProperty("to").ValueKind);
        Assert.Equal(2, report.GetProperty("categories").GetArrayLength());
        var all = await client.GetFromJsonAsync<ReportResponse>($"{Reports}?currency=VND");
        Assert.Equal(70, all!.NetMinor);
        Assert.Null(all.From);
        Assert.Null(all.To);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{Transactions}/{distant.Id}")).StatusCode);
        var after = await client.GetFromJsonAsync<JsonElement>(Reports + future);
        Assert.Equal(-20, after.GetProperty("netMinor").GetInt64());
    }

    [Fact]
    public async Task WalletBalanceDefaultsToTodayWhileProjectionIncludesTomorrow()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var income = await SystemCategoryAsync(client, "income.other");
        var today = DateOnly.FromDateTime(api.Clock.GetUtcNow().UtcDateTime);
        foreach (var date in new[] { today, today.AddDays(1) })
        {
            await CreateAsync<TransactionResponse>(client, Transactions, new
            {
                walletId = cash.Id,
                categoryId = income.Id,
                amountMinor = 75,
                occurredAt = date.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc),
                localDate = date,
                includeInReports = false
            });
        }
        var wallet = Assert.Single((await client.GetFromJsonAsync<WalletResponse[]>(Wallets))!, w => w.Id == cash.Id);
        Assert.Equal(75, wallet.BalanceMinor);
        Assert.Equal(150, wallet.ProjectedBalanceMinor);
        Assert.Equal(wallet, await client.GetFromJsonAsync<WalletResponse>($"{Wallets}/{cash.Id}"));
    }

    [Fact]
    public async Task EditsMoveMoneyBetweenWalletsAndMonthsAndDeletionRetainsDetails()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, name: "Bank");
        var food = await CreateExpenseAsync(client);
        var income = await SystemCategoryAsync(client, "income.other");
        var item = await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, food.Id, 300));
        Assert.True(item.IncludeInReports);
        Assert.Equal(-300, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        var url = $"{Transactions}/{item.Id}";
        using var edit = await client.PutAsJsonAsync(url, new
        {
            walletId = bank.Id,
            categoryId = income.Id,
            amountMinor = 720,
            occurredAt = "2026-12-31T18:00:00Z",
            localDate = "2027-01-01",
            note = "January payroll"
        });
        Assert.Equal(HttpStatusCode.OK, edit.StatusCode);
        var saved = await client.GetFromJsonAsync<TransactionResponse>(url);
        Assert.Equal("income", saved!.Type);
        Assert.Equal("January payroll", saved.Note);
        Assert.Equal(0, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        var bankBalance = await GetWalletAsync(client, bank.Id);
        Assert.Equal(0, bankBalance.BalanceMinor);
        Assert.Equal(720, bankBalance.ProjectedBalanceMinor);
        Assert.Empty((await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.Categories);
        var january = $"{Reports}?from=2027-01-01T00:00:00Z&to=2027-02-01T00:00:00Z&walletId={bank.Id}";
        Assert.Equal(720, (await client.GetFromJsonAsync<ReportResponse>(january))!.NetMinor);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.DeleteAsync(url)).StatusCode);
        Assert.Equal(0, (await GetWalletAsync(client, bank.Id)).BalanceMinor);
        Assert.Equal(0, (await client.GetFromJsonAsync<ReportResponse>(january))!.NetMinor);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{Categories}/{food.Id}")).StatusCode);

        await using var db = api.OpenDatabase();
        var deleted = await db.Transactions.IgnoreQueryFilters().SingleAsync(t => t.Id == item.Id);
        Assert.True(deleted.IsDeleted);
        Assert.Equal(saved.AmountMinor, deleted.AmountMinor);
        Assert.Equal(saved.Note, deleted.Note);
        Assert.Equal(saved.CategoryId, deleted.CategoryId);
        Assert.Equal(deleted.OwnerId, deleted.CreatedBy);
        Assert.Equal(deleted.OwnerId, deleted.LastEditedBy);
    }

    [Fact]
    public async Task ReportsNeverAddDifferentCurrenciesAndWalletFiltersAreConsistent()
    {
        using var client = await SignInAsync();
        var vnd = await CreateWalletAsync(client);
        var usd = await CreateWalletAsync(client, "USD");
        var food = await CreateExpenseAsync(client);
        await CreateAsync<TransactionResponse>(client, Transactions, Entry(vnd.Id, food.Id, 11000));
        await CreateAsync<TransactionResponse>(client, Transactions, Entry(usd.Id, food.Id, 123));
        var report = await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND");
        Assert.Equal(-11000, report!.NetMinor);
        Assert.Equal("USD", Assert.Single(report.OmittedCurrencies));
        Assert.Equal(11000, Assert.Single(report.Categories).AmountMinor);

        var one = await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&walletId={usd.Id}");
        Assert.Equal("USD", one!.Currency);
        Assert.Equal(-123, one.NetMinor);
        Assert.Empty(one.OmittedCurrencies);
        var filtered = await client.GetFromJsonAsync<TransactionResponse[]>($"{Transactions}{December}&walletId={usd.Id}");
        Assert.Equal(usd.Id, Assert.Single(filtered!).WalletId);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync($"{Monthly}&walletId={usd.Id}&currency=VND")).StatusCode);
    }

    [Fact]
    public async Task SystemCategoriesAreReadOnlyAndHiddenTransactionsStillBlockDeletion()
    {
        using var client = await SignInAsync();
        foreach (var key in new[] { "expense.other", "expense.transport.vehicle_wash" })
        {
            var system = await SystemCategoryAsync(client, key);
            var systemUrl = $"{Categories}/{system.Id}";
            Assert.Equal(HttpStatusCode.Forbidden, (await client.PutAsJsonAsync(systemUrl, new { name = "Renamed" })).StatusCode);
            Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync(systemUrl)).StatusCode);
        }

        var wallet = await CreateWalletAsync(client);
        var food = await CreateExpenseAsync(client);
        var item = await CreateAsync<TransactionResponse>(client, Transactions, Entry(wallet.Id, food.Id));
        var categoryUrl = $"{Categories}/{food.Id}";
        using var blocked = await client.DeleteAsync(categoryUrl);
        Assert.Equal(HttpStatusCode.Conflict, blocked.StatusCode);
        Assert.Equal("application/problem+json", blocked.Content.Headers.ContentType?.MediaType);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{Wallets}/{wallet.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await client.DeleteAsync(categoryUrl)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"{Transactions}/{item.Id}")).StatusCode);
        await AssertOnlyStarterWalletAsync(client);
        Assert.Empty((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions + December))!);
        Assert.Empty((await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.Categories);
        using var rejected = await client.PostAsJsonAsync(Transactions, Entry(wallet.Id, food.Id));
        Assert.Equal(HttpStatusCode.NotFound, rejected.StatusCode);
        await using var db = api.OpenDatabase();
        Assert.False((await db.Transactions.IgnoreQueryFilters().SingleAsync(t => t.Id == item.Id)).IsDeleted);
    }

    [Fact]
    public async Task AccountsCannotReadChangeOrReferenceEachOthersRecords()
    {
        using var alice = await SignInAsync();
        using var bob = await SignInAsync();
        var cash = await CreateWalletAsync(alice);
        var food = await CreateExpenseAsync(alice);
        var item = await CreateAsync<TransactionResponse>(alice, Transactions, Entry(cash.Id, food.Id));
        var otherWallet = await CreateWalletAsync(bob);
        var otherCategory = await CreateExpenseAsync(bob);
        foreach (var url in new[] { $"{Wallets}/{cash.Id}", $"{Categories}/{food.Id}", $"{Transactions}/{item.Id}" })
        {
            Assert.Equal(HttpStatusCode.NotFound, (await bob.GetAsync(url)).StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, (await bob.DeleteAsync(url)).StatusCode);
        }
        var valid = Entry(otherWallet.Id, otherCategory.Id);
        Assert.Equal(HttpStatusCode.NotFound, (await bob.PutAsJsonAsync($"{Transactions}/{item.Id}", valid)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await bob.PostAsJsonAsync(Transactions, Entry(cash.Id, otherCategory.Id))).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await bob.PostAsJsonAsync(Transactions, Entry(otherWallet.Id, food.Id))).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await bob.GetAsync($"{Monthly}&walletId={cash.Id}")).StatusCode);
        Assert.Empty((await bob.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.Categories);
        Assert.Empty((await bob.GetFromJsonAsync<TransactionResponse[]>(Transactions + December))!);
        var visible = (await bob.GetFromJsonAsync<WalletResponse[]>(Wallets))!;
        Assert.Equal(2, visible.Length);
        Assert.Contains(visible, w => w.Id == otherWallet.Id);
        Assert.Contains(visible, w => w.Name == "Leather Wallet");
        Assert.DoesNotContain((await bob.GetFromJsonAsync<CategoryResponse[]>(Categories))!, c => c.Id == food.Id);
        Assert.Equal(-item.AmountMinor, (await GetWalletAsync(alice, cash.Id)).BalanceMinor);
    }

    [Fact]
    public async Task AllCoreRoutesRequireAuthentication()
    {
        using var anonymous = api.Factory.CreateClient();
        foreach (var path in new[] { Wallets, Categories, Transactions })
        {
            var item = $"{path}/{Guid.CreateVersion7()}";
            Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync(path)).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync(item)).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.PostAsJsonAsync(path, new { })).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.PutAsJsonAsync(item, new { })).StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.DeleteAsync(item)).StatusCode);
        }
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync(Monthly)).StatusCode);
    }

    [Fact]
    public async Task SoftDeletionDoesNotRevokeAnAlreadyIssuedJwt()
    {
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        await CreateWalletAsync(client);
        await using var db = api.OpenDatabase();
        var account = await db.Users.SingleAsync(u => u.Email == email);
        account.IsDeleted = true;
        await db.SaveChangesAsync();

        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync(Wallets)).StatusCode);
        using var write = await client.PostAsJsonAsync(Categories, new { name = "Rent", type = "expense" });
        Assert.Equal(HttpStatusCode.Created, write.StatusCode);
    }

    [Fact]
    public async Task RenamesPreserveWalletCurrencyAndCategoryDirection()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var income = await CreateAsync<CategoryResponse>(client, Categories, new { name = "Salary", type = "income" });
        await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, income.Id));
        var wallet = $"{Wallets}/{cash.Id}";
        var category = $"{Categories}/{income.Id}";
        using var changeCurrency = await client.PutAsJsonAsync(wallet, new { name = "Bank", currency = "USD" });
        using var changeType = await client.PutAsJsonAsync(category, new { name = "Lunch", type = "expense" });
        Assert.Equal(HttpStatusCode.BadRequest, changeCurrency.StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, changeType.StatusCode);
        using var renameWallet = await client.PutAsJsonAsync(wallet, new { name = " Bank " });
        using var renameCategory = await client.PutAsJsonAsync(category, new { name = " Pay " });
        Assert.Equal(HttpStatusCode.OK, renameWallet.StatusCode);
        Assert.Equal(HttpStatusCode.OK, renameCategory.StatusCode);
        Assert.Equal(cash with { Name = "Bank", BalanceMinor = 500, ProjectedBalanceMinor = 500, TransactionCount = 1 }, await GetWalletAsync(client, cash.Id));
        Assert.Equal(income with { Name = "Pay" }, await client.GetFromJsonAsync<CategoryResponse>(category));
    }

    [Fact]
    public async Task InvalidRequestsReturnFieldErrorsWithoutWriting()
    {
        using var client = await SignInAsync();
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Wallets, new { name = " ", currency = "VND" }), "name");
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Wallets, new { name = "Card", currency = "VND", type = "unknown" }), "type");
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Wallets, new { name = "Cash", currency = "US" }), "currency");
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Categories, new { name = "Loan", type = "debt" }), "type");
        await AssertFieldErrorAsync(await client.GetAsync(Monthly), "currency");
        await AssertFieldErrorAsync(await client.GetAsync($"{Transactions}?from=invalid"), "from");
        await AssertFieldErrorAsync(await client.GetAsync($"{Transactions}?from=2026-12-01T00:00:00Z&to=2026-12-01T00:00:00Z"), "to");
        await AssertFieldErrorAsync(await client.GetAsync($"{Reports}?from=2026-02-29T00:00:00Z&currency=VND"), "from");
        await AssertFieldErrorAsync(await client.GetAsync($"{Wallets}?asOf=invalid"), "asOf");
        await AssertOnlyStarterWalletAsync(client);

        var wallet = await CreateWalletAsync(client);
        var category = await CreateExpenseAsync(client);
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Transactions, new { }), "categoryId");
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Transactions, Entry(wallet.Id, category.Id, 0)), "amountMinor");
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Transactions, Entry(wallet.Id, category.Id, -1)), "amountMinor");
        var invalidInstant = new
        {
            walletId = wallet.Id,
            categoryId = category.Id,
            amountMinor = 5,
            occurredAt = "2026-12-01T09:30:00",
            localDate = "2026-12-01"
        };
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Transactions, invalidInstant), "occurredAt");
        Assert.Equal(0, (await GetWalletAsync(client, wallet.Id)).TransactionCount);
    }

    [Fact]
    public async Task DeletingLastTransactionReleasesCategoryAndDeletedCategoryCannotBeReused()
    {
        using var client = await SignInAsync();
        var wallet = await CreateWalletAsync(client);
        var category = await CreateExpenseAsync(client);
        var entry = Entry(wallet.Id, category.Id);
        var saved = await CreateAsync<TransactionResponse>(client, Transactions, entry);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{Transactions}/{saved.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{Categories}/{category.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"{Categories}/{category.Id}")).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transactions, entry)).StatusCode);
    }

    [Fact]
    public async Task LargeIntegerSumsRemainExactAndExcludedEditsKeepTheirFlag()
    {
        using var client = await SignInAsync();
        var wallet = await CreateWalletAsync(client);
        var income = await SystemCategoryAsync(client, "income.other");
        var entry = Entry(wallet.Id, income.Id, long.MaxValue);
        await CreateAsync<TransactionResponse>(client, Transactions, entry);
        var extra = await CreateAsync<TransactionResponse>(client, Transactions, Entry(wallet.Id, income.Id, 1));
        const decimal total = (decimal)long.MaxValue + 1;
        Assert.Equal(total, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
        Assert.Equal(total, (await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.NetMinor);

        var url = $"{Transactions}/{extra.Id}";
        var excluded = new
        {
            walletId = wallet.Id,
            categoryId = income.Id,
            amountMinor = 2,
            occurredAt = "2026-12-14T05:00:00Z",
            localDate = "2026-12-14",
            includeInReports = false
        };
        Assert.Equal(HttpStatusCode.OK, (await client.PutAsJsonAsync(url, excluded)).StatusCode);
        Assert.Equal(HttpStatusCode.OK, (await client.PutAsJsonAsync(url, Entry(wallet.Id, income.Id, 3))).StatusCode);
        Assert.Equal(long.MaxValue, (await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.NetMinor);
        Assert.Equal(total + 2, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
        await using var db = api.OpenDatabase();
        var flags = await db.Transactions.IgnoreQueryFilters(["Owner", "VisibleWallet"])
            .Where(t => t.WalletId == wallet.Id).ToDictionaryAsync(t => t.Id, t => t.ReportFlagOverridden);
        Assert.True(flags[extra.Id]);
        Assert.Single(flags.Values, flag => !flag);
    }

    private static async Task AssertFieldErrorAsync(HttpResponseMessage response, string field)
    {
        using (response)
        {
            Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
            var body = await response.Content.ReadFromJsonAsync<JsonElement>();
            Assert.True(body.GetProperty("errors").TryGetProperty(field, out _), body.ToString());
        }
    }

    [Fact]
    public async Task AStaleEditCannotChangeASoftDeletedTransaction()
    {
        using var client = await SignInAsync();
        var wallet = await CreateWalletAsync(client);
        var food = await CreateExpenseAsync(client);
        var entry = await CreateAsync<TransactionResponse>(client, Transactions, Entry(wallet.Id, food.Id));
        await using var setup = api.OpenDatabase();
        var owner = await setup.Wallets.IgnoreQueryFilters().Where(w => w.Id == wallet.Id).Select(w => w.OwnerId).SingleAsync();
        await using var stale = api.OpenDatabase(owner);
        var transaction = await stale.Transactions.SingleAsync(t => t.Id == entry.Id);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{Transactions}/{entry.Id}")).StatusCode);
        transaction.AmountMinor++;
        await Assert.ThrowsAsync<DbUpdateConcurrencyException>(() => stale.SaveChangesAsync());
        Assert.Equal(0, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
    }

    [Fact]
    public async Task OpeningFailureRollsBackWalletInsert()
    {
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        await using var lookup = api.OpenDatabase();
        var owner = await lookup.Users.Where(u => u.Email == email).Select(u => u.Id).SingleAsync();
        await using var db = api.OpenDatabase(owner);
        // Force the second insert to violate the database amount constraint.
        db.SavingChanges += (_, _) =>
        {
            foreach (var row in db.ChangeTracker.Entries<Transaction>()) row.Entity.AmountMinor = 0;
        };
        var service = new WalletService(db, api.Clock, new IconPackService(db, api.Clock));
        await Assert.ThrowsAsync<DbUpdateException>(() => service.CreateAsync(new CreateWalletRequest
        {
            Name = "Cash",
            Currency = "VND",
            OpeningBalanceMinor = 10,
            LocalDate = new DateOnly(2026, 12, 1)
        }, default));
        await AssertOnlyStarterWalletAsync(client);
    }

    [Fact]
    public async Task IconCatalogHasExactlyOneSystemIconForEverySeededCategory()
    {
        await using var db = api.OpenDatabase();
        var keys = await db.Categories.IgnoreQueryFilters(["Owner"]).Where(c => c.SystemKey != null)
            .Select(c => c.SystemKey!).ToListAsync();
        using var data = typeof(IconPackService).Assembly.GetManifestResourceStream("OurMoney.Api.Icons.json")!;
        using var catalog = await JsonDocument.ParseAsync(data);
        var icons = catalog.RootElement.EnumerateArray().Where(i => i.GetProperty("pack").GetString() == "system")
            .Select(i => i.GetProperty("key").GetString());
        Assert.Equal(keys.Order(), icons.Order());
    }

    [Theory]
    [InlineData("regular", 100, "income.other")]
    [InlineData("regular", -100, "expense.other")]
    [InlineData("credit", -100, "expense.other")]
    public async Task OpeningIsAnOrdinaryExcludedEntry(string type, long amount, string key)
    {
        using var client = await SignInAsync();
        var wallet = await CreateAsync<WalletResponse>(client, Wallets, new
        {
            name = "Card",
            type,
            currency = "VND",
            icon = "basic.card",
            creditLimitMinor = type == "credit" ? 80 : (int?)null,
            openingBalanceMinor = amount,
            localDate = "2026-12-14"
        });
        Assert.Equal(amount, wallet.BalanceMinor);
        Assert.Equal(1, wallet.TransactionCount);
        Assert.Equal("basic.card", wallet.Icon);
        if (type == "credit")
        {
            Assert.Equal(100m, wallet.AmountOwedMinor);
            Assert.Equal(-20m, wallet.AvailableCreditMinor);
        }
        var item = Assert.Single((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!);
        Assert.Equal((await SystemCategoryAsync(client, key)).Id, item.CategoryId);
        Assert.Equal(wallet.Id, item.WalletId);
        Assert.Equal(new DateOnly(2026, 12, 14), item.LocalDate);
        Assert.Equal(Math.Abs(amount), item.AmountMinor);
        Assert.Equal("Opening balance", item.Note);
        Assert.False(item.IncludeInReports);
        Assert.Empty((await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&walletId={wallet.Id}"))!.Categories);
        Assert.Equal(0, (await client.GetFromJsonAsync<WalletResponse>($"{Wallets}/{wallet.Id}?asOf=2026-12-13"))!.BalanceMinor);
        Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync($"{Transactions}/{item.Id}")).StatusCode);
        Assert.Equal(0, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
    }

    [Fact]
    public async Task ArchivingRetainsHistoryAndReportsButPreventsNewEntries()
    {
        using var client = await SignInAsync();
        var wallet = await CreateWalletAsync(client);
        var path = $"{Wallets}/{wallet.Id}";
        var entry = Entry(wallet.Id, (await SystemCategoryAsync(client, "income.other")).Id);
        await CreateAsync<TransactionResponse>(client, Transactions, entry);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PutAsJsonAsync(path, new { name = "X", type = "credit" })).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PutAsJsonAsync(path, new { name = "X", creditLimitMinor = 1 })).StatusCode);
        (await client.PutAsJsonAsync(path, new { name = "Old", isArchived = true })).EnsureSuccessStatusCode();
        Assert.True((await GetWalletAsync(client, wallet.Id)).IsArchived);
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transactions, entry)).StatusCode);
        Assert.Single((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!);
        Assert.Equal(500, (await client.GetFromJsonAsync<ReportResponse>(Monthly + "&currency=VND"))!.NetMinor);
        (await client.PutAsJsonAsync(path, new { name = "Cash", isArchived = false })).EnsureSuccessStatusCode();
        await CreateAsync<TransactionResponse>(client, Transactions, entry);
    }

    [Fact]
    public async Task BrandPacksAreAlwaysFreeRegardlessOfEarlierGrants()
    {
        const string packs = "/api/v1/icon-packs";
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        var defaults = new[] { "banks", "basic", "ewallets", "system" };
        Assert.Equal(defaults, (await client.GetFromJsonAsync<string[]>(packs))!.Order());
        var bank = await CreateAsync<WalletResponse>(client, Wallets, new { name = "Bank", currency = "VND", icon = "bank.vcb" });
        Assert.Equal("bank.vcb", bank.Icon);

        await using var db = api.OpenDatabase();
        var owner = await db.Users.Where(u => u.Email == email).Select(u => u.Id).SingleAsync();
        var access = new IconPackService(db, api.Clock);
        foreach (var key in new[] { "banks", "ewallets" })
        {
            await Assert.ThrowsAsync<ArgumentException>(() => access.SetAccessAsync(owner, key, true));
            await Assert.ThrowsAsync<ArgumentException>(() => access.SetAccessAsync(owner, key, false));
            db.UserIconPacks.Add(new UserIconPack
            {
                UserId = owner,
                PackKey = key,
                GrantedAt = DateTime.UnixEpoch,
                GrantSource = "manual",
                RevokedAt = key == "ewallets" ? api.Clock.GetUtcNow().UtcDateTime : null
            });
        }
        await db.SaveChangesAsync();
        Assert.Equal(defaults, (await client.GetFromJsonAsync<string[]>(packs))!.Order());
        var wallet = await CreateAsync<WalletResponse>(client, Wallets, new { name = "MoMo", currency = "VND", icon = "ewallet.momo" });
        Assert.Equal("ewallet.momo", wallet.Icon);
    }

    [Fact]
    public async Task IconAccessIsAccountScopedAndRevocationPreservesExistingSelections()
    {
        const string packs = "/api/v1/icon-packs";
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        using var other = await SignInAsync();
        await using var db = api.OpenDatabase();
        var owner = await db.Users.Where(u => u.Email == email).Select(u => u.Id).SingleAsync();
        var access = new IconPackService(db, api.Clock);
        var request = new { name = "Trip", currency = "VND", type = "credit", icon = "event.tent", creditLimitMinor = 120 };
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(Wallets, request)).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(Wallets, request with { icon = "basic.fake" })).StatusCode);
        await AssertOnlyStarterWalletAsync(client);
        await access.SetAccessAsync(owner, "travel", true);
        Assert.Contains("travel", (await client.GetFromJsonAsync<string[]>(packs))!);
        Assert.Equal(HttpStatusCode.BadRequest, (await other.PostAsJsonAsync(Wallets, request)).StatusCode);
        var wallet = await CreateAsync<WalletResponse>(client, Wallets, request);
        Assert.Equal(0, wallet.TransactionCount);
        var path = $"{Wallets}/{wallet.Id}";
        await access.SetAccessAsync(owner, "travel", false);
        Assert.DoesNotContain("travel", (await client.GetFromJsonAsync<string[]>(packs))!);
        (await client.PutAsJsonAsync(path, new { name = "Renamed", icon = request.icon })).EnsureSuccessStatusCode();
        var renamed = await GetWalletAsync(client, wallet.Id);
        Assert.Equal(request.icon, renamed.Icon);
        Assert.Equal(120L, renamed.CreditLimitMinor);
        (await client.PutAsJsonAsync(path, new { name = "New", icon = "basic.wallet", creditLimitMinor = (long?)null })).EnsureSuccessStatusCode();
        Assert.Null((await GetWalletAsync(client, wallet.Id)).AvailableCreditMinor);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PutAsJsonAsync(path, new { name = "X", icon = request.icon })).StatusCode);
        await access.SetAccessAsync(owner, "travel", true);
        (await client.PutAsJsonAsync(path, new { name = "X", icon = request.icon })).EnsureSuccessStatusCode();
    }

    private static async Task AssertOnlyStarterWalletAsync(HttpClient client)
    {
        var starter = Assert.Single((await client.GetFromJsonAsync<WalletResponse[]>(Wallets))!);
        Assert.Equal("Leather Wallet", starter.Name);
        Assert.Equal(0, starter.BalanceMinor);
        Assert.Equal(0, starter.TransactionCount);
    }

    private async Task<HttpClient> SignInAsync(string? email = null, bool login = false, WebApplicationFactory<Program>? factory = null)
    {
        var client = (factory ?? api.Factory).CreateClient();
        var credentials = new { email = email ?? $"{Guid.NewGuid():N}@example.com", password = Password };
        if (!login)
        {
            using var signup = await client.PostAsJsonAsync("/api/v1/auth/signup", new { credentials.email });
            signup.EnsureSuccessStatusCode();
            await api.Mail.ConfirmAsync(client, credentials.email, Password);
        }
        using var result = await client.PostAsJsonAsync("/api/v1/auth/login", credentials);
        result.EnsureSuccessStatusCode();
        var session = await result.Content.ReadFromJsonAsync<SessionResponse>();
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", session!.AccessToken);
        return client;
    }

    private static async Task<T> CreateAsync<T>(HttpClient client, string path, object body)
    {
        using var response = await client.PostAsJsonAsync(path, body);
        Assert.Equal(HttpStatusCode.Created, response.StatusCode);
        Assert.NotNull(response.Headers.Location);
        return (await response.Content.ReadFromJsonAsync<T>())!;
    }

    private static Task<WalletResponse> CreateWalletAsync(HttpClient client, string currency = "VND", string name = "Cash") =>
        CreateAsync<WalletResponse>(client, Wallets, new { name, currency });

    private static async Task<WalletResponse> GetWalletAsync(HttpClient client, Guid id) =>
        (await client.GetFromJsonAsync<WalletResponse>($"{Wallets}/{id}?asOf=2026-12-31"))!;

    private static Task<CategoryResponse> CreateExpenseAsync(HttpClient client) =>
        CreateAsync<CategoryResponse>(client, Categories, new { name = "Food", type = "expense" });

    private static async Task<CategoryResponse> SystemCategoryAsync(HttpClient client, string key) =>
        (await client.GetFromJsonAsync<CategoryResponse[]>(Categories))!.Single(c => c.SystemKey == key);

    private static object Entry(Guid walletId, Guid categoryId, long amountMinor = 500) =>
        new { walletId, categoryId, amountMinor, occurredAt = "2026-12-14T05:00:00Z", localDate = "2026-12-14" };

    private sealed record ReportFixture(string Month, string Currency, FixtureTransaction[] Transactions, FixtureTotals Expected);
    private sealed record FixtureTransaction(string Category, long AmountMinor, DateTime OccurredAt, DateOnly LocalDate, bool IncludeInReports);
    private sealed record FixtureTotals(long BalanceMinor, long InflowMinor, long OutflowMinor, long NetMinor, Dictionary<string, long> Categories);
}
