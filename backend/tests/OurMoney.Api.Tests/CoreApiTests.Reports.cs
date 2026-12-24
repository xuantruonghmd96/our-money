using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    private const string Settings = Reports + "/settings";
    private const string Debts = Reports + "/debts";
    private const string AllTime = Reports + "?period=all";

    [Fact]
    public async Task ReportingPreferencesAreValidatedAndScopedToTheSignedInAccount()
    {
        using var anonymous = api.Factory.CreateClient();
        foreach (var url in new[] { Settings, Debts, AllTime })
            Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync(url)).StatusCode);

        var email = $"{Guid.NewGuid():N}@example.com";
        using var alice = await SignInAsync(email);
        using var bob = await SignInAsync();
        var defaults = new ReportSettings("VND", 1);
        Assert.Equal(defaults, await alice.GetFromJsonAsync<ReportSettings>(Settings));
        await AssertFieldErrorAsync(await alice.PutAsJsonAsync(Settings, new { baseCurrency = "USD" }), "weekStartsOn");
        await AssertFieldErrorAsync(await alice.PutAsJsonAsync(Settings, new { baseCurrency = "usd", weekStartsOn = 0 }), "baseCurrency");
        await AssertFieldErrorAsync(await alice.PutAsJsonAsync(Settings, new { baseCurrency = "USD", weekStartsOn = 7 }), "weekStartsOn");
        Assert.Equal(HttpStatusCode.BadRequest, (await alice.PutAsJsonAsync(Settings,
            new { userId = Guid.NewGuid(), baseCurrency = "USD", weekStartsOn = 1 })).StatusCode);
        Assert.Equal(defaults, await alice.GetFromJsonAsync<ReportSettings>(Settings));

        var preferences = new ReportSettings("USD", 0);
        await using var db = api.OpenDatabase();
        var previousStamp = await db.Users.Where(u => u.Email == email).Select(u => u.ConcurrencyStamp).SingleAsync();
        var saved = await alice.PutAsJsonAsync(Settings, preferences);
        saved.EnsureSuccessStatusCode();
        Assert.Equal(preferences, await saved.Content.ReadFromJsonAsync<ReportSettings>());
        using var fresh = await SignInAsync(email, login: true);
        Assert.Equal(preferences, await fresh.GetFromJsonAsync<ReportSettings>(Settings));
        Assert.Equal(defaults, await bob.GetFromJsonAsync<ReportSettings>(Settings));
        var week = $"{Reports}?period=week&anchor=2026-12-13&asOf=2026-12-15";
        var sunday = await fresh.GetFromJsonAsync<ReportResponse>(week);
        Assert.Equal("USD", sunday!.Currency);
        Assert.Equal(new DateTime(2026, 12, 13), sunday.From!.Value.Date);
        Assert.Equal(new DateTime(2026, 12, 16), sunday.To!.Value.Date);
        var monday = await bob.GetFromJsonAsync<ReportResponse>(week);
        Assert.Equal(new DateTime(2026, 12, 7), monday!.From!.Value.Date);
        Assert.Equal(new DateTime(2026, 12, 14), monday.To!.Value.Date);

        var user = await db.Users.SingleAsync(u => u.Email == email);
        Assert.NotEqual(previousStamp, user.ConcurrencyStamp);
        Assert.Equal(api.Clock.Now.UtcDateTime.Ticks / 10, user.ClientUpdatedAt.Ticks / 10);
        user.IsDeleted = true;
        await db.SaveChangesAsync();
        foreach (var url in new[] { Settings, Debts, AllTime })
            Assert.Equal(HttpStatusCode.NotFound, (await fresh.GetAsync(url)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await fresh.PutAsJsonAsync(Settings, defaults)).StatusCode);
    }

    [Fact]
    public async Task NamedPeriodsUseLocalDatesAndBaseCurrencyAndKeepLegacyWalletReports()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, "USD");
        var food = await CreateExpenseAsync(client);
        var salary = await SystemCategoryAsync(client, "income.other");
        var body = new
        {
            walletId = cash.Id,
            categoryId = food.Id,
            amountMinor = 10,
            occurredAt = "2026-11-30T18:00:00Z",
            localDate = "2026-12-01",
            includeInReports = true
        };
        await CreateAsync<TransactionResponse>(client, Transactions, body);
        await CreateAsync<TransactionResponse>(client, Transactions, body with { amountMinor = 15 });
        await CreateAsync<TransactionResponse>(client, Transactions, body with { categoryId = salary.Id, amountMinor = 100 });
        await CreateAsync<TransactionResponse>(client, Transactions, body with { includeInReports = false });
        await CreateAsync<TransactionResponse>(client, Transactions, body with { localDate = "2026-11-30" });
        await CreateAsync<TransactionResponse>(client, Transactions, body with { localDate = "2026-12-02" });
        await CreateAsync<TransactionResponse>(client, Transactions, body with { walletId = bank.Id, amountMinor = 80 });

        foreach (var (query, startMonth, expenses) in new[] {
            ("period=day&asOf=2026-12-01", 12, 25),
            ("period=month&anchor=2026-12-15&asOf=2026-12-01", 12, 25),
            ("period=quarter&asOf=2026-12-01", 10, 35),
            ("period=year&asOf=2026-12-01", 1, 35),
            ("period=custom&from=2026-12-01T00:00:00%2B07:00&to=2026-12-02T00:00:00%2B07:00", 12, 25) })
        {
            var report = await client.GetFromJsonAsync<ReportResponse>($"{Reports}?{query}");
            Assert.Equal(new DateTime(2026, startMonth, 1), report!.From!.Value.Date);
            Assert.Equal(new DateTime(2026, 12, 2), report.To!.Value.Date);
            Assert.Equal(100, report.InflowMinor);
            Assert.Equal(expenses, report.OutflowMinor);
            Assert.Equal(100 - expenses, report.NetMinor);
            Assert.Equal([new CategoryTotal(salary.Id, "income", 100), new CategoryTotal(food.Id, "expense", expenses)], report.Categories);
            Assert.Equal("USD", Assert.Single(report.OmittedCurrencies));
            Assert.Equal(new DebtTotals(0, 0), report.Debt);
        }

        var all = await client.GetFromJsonAsync<ReportResponse>(AllTime);
        Assert.Null(all!.From);
        Assert.Null(all.To);
        Assert.Equal(55, all.NetMinor);
        var foreign = await client.GetFromJsonAsync<ReportResponse>($"{AllTime}&walletId={bank.Id}");
        Assert.Equal("VND", foreign!.Currency);
        Assert.Empty(foreign.Categories);
        Assert.Equal("USD", Assert.Single(foreign.OmittedCurrencies));
        Assert.Equal(-80, (await client.GetFromJsonAsync<ReportResponse>($"{Reports}?walletId={bank.Id}"))!.NetMinor);
        (await client.PutAsJsonAsync(Settings, new ReportSettings("USD", 1))).EnsureSuccessStatusCode();
        var changed = await client.GetFromJsonAsync<ReportResponse>(AllTime);
        Assert.Equal(-80, changed!.NetMinor);
        Assert.Equal("VND", Assert.Single(changed.OmittedCurrencies));
        Assert.Equal(55, (await client.GetFromJsonAsync<ReportResponse>($"{Reports}?currency=VND"))!.NetMinor);
    }

    [Fact]
    public async Task ReportsRejectAmbiguousOrInvalidPeriods()
    {
        using var client = await SignInAsync();
        foreach (var (query, field) in new[] {
            ("period=decade", "period"), ("period=custom&from=2026-12-01T00:00:00Z", "to"),
            ("period=day&to=2026-12-01T00:00:00Z", "to"), ("period=all&anchor=2026-12-01", "anchor"),
            ("period=year&currency=USD", "currency"), ("currency=VND&asOf=2026-12-01", "asOf"),
            ("period=quarter&anchor=2026-02-29", "anchor"), ("period=future&anchor=2026-12-01", "anchor"),
            ("period=future&asOf=9999-12-31", "asOf") })
            await AssertFieldErrorAsync(await client.GetAsync($"{Reports}?{query}"), field);
    }

    [Fact]
    public async Task DebtActivityUsesAllPeriodEntriesWhileBalancesUseAllDebtPerPerson()
    {
        using var client = await SignInAsync();
        using var other = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var card = await CreateWalletAsync(client, name: "Card");
        var usd = await CreateWalletAsync(client, "USD");
        var minh = await CreateAsync<ParticipantResponse>(client, Participants, new { name = "Minh", avatar = "basic.wallet" });
        var lan = await CreateAsync<ParticipantResponse>(client, Participants, new { name = "Lan" });
        var catalog = (await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true"))!;
        var ids = catalog.Where(c => c.Type == "debt").ToDictionary(c => c.SystemKey!, c => c.Id);
        Task<TransactionResponse> Add(Guid walletId, string key, long amountMinor, Guid? participantId,
            bool includeInReports = true, string localDate = Day) =>
            CreateAsync<TransactionResponse>(client, Transactions, new
            {
                walletId,
                categoryId = ids[key],
                amountMinor,
                participantId,
                includeInReports,
                localDate,
                occurredAt = Instant
            });

        await Add(cash.Id, "debt.lend", 100, minh.Id);
        await Add(card.Id, "debt.collect", 20, minh.Id);
        await Add(cash.Id, "debt.collect", 30, minh.Id, false, "2026-12-15");
        await Add(cash.Id, "debt.borrow", 70, lan.Id);
        await Add(cash.Id, "debt.repay", 10, lan.Id);
        await Add(cash.Id, "debt.repay", 60, lan.Id, true, "2026-11-01");
        await Add(card.Id, "debt.lend", 25, null, false);
        await Add(usd.Id, "debt.borrow", 5, minh.Id);
        var deleted = await Add(cash.Id, "debt.borrow", 900, null);
        (await client.DeleteAsync($"{Transactions}/{deleted.Id}")).EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync($"{Wallets}/{card.Id}", new { name = "Card", isArchived = true })).EnsureSuccessStatusCode();

        var month = $"{Reports}?period=month&anchor={Day}&asOf=2027-01-01";
        var report = await client.GetFromJsonAsync<ReportResponse>(month);
        Assert.Empty(report!.Categories);
        Assert.Equal(0, report.InflowMinor);
        Assert.Equal(0, report.OutflowMinor);
        Assert.Equal(new DebtTotals(75, 60), report.Debt);
        Assert.Equal(-60, report.OpeningBalanceMinor);
        Assert.Equal(-75, report.EndingBalanceMinor);
        Assert.Equal("USD", Assert.Single(report.OmittedCurrencies));
        Assert.Equal(new DebtTotals(70, 60),
            (await client.GetFromJsonAsync<ReportResponse>($"{month}&walletId={cash.Id}"))!.Debt);
        var balances = await client.GetFromJsonAsync<DebtBalances>(Debts);
        Assert.Equal("VND", balances!.Currency);
        Assert.Equal("USD", Assert.Single(balances.OmittedCurrencies));
        Assert.Equal(new DebtTotals(75, 0), balances.Totals);
        Assert.Equal(3, balances.People.Count);
        var person = Assert.Single(balances.People, p => p.ParticipantId == minh.Id);
        Assert.Equal(50, person.BalanceMinor);
        Assert.Equal(minh.Name, person.ParticipantName);
        Assert.Equal(minh.Avatar, person.Avatar);
        Assert.Equal(new DateOnly(2026, 12, 15), person.LastLocalDate);
        Assert.Equal(ids["debt.collect"], person.LastCategoryId);
        Assert.Equal(0, Assert.Single(balances.People, p => p.ParticipantId == lan.Id).BalanceMinor);
        Assert.Equal(25, Assert.Single(balances.People, p => p.ParticipantId is null).BalanceMinor);
        Assert.Empty((await other.GetFromJsonAsync<DebtBalances>(Debts))!.People);
        Assert.Equal(new DebtTotals(0, 0), (await other.GetFromJsonAsync<ReportResponse>(month))!.Debt);
        Assert.Equal(HttpStatusCode.NotFound, (await other.GetAsync($"{month}&walletId={cash.Id}")).StatusCode);

        (await client.DeleteAsync($"{Participants}/{minh.Id}")).EnsureSuccessStatusCode();
        var someone = Assert.Single((await client.GetFromJsonAsync<DebtBalances>(Debts))!.People, p => p.ParticipantId is null);
        Assert.Equal(75, someone.BalanceMinor);
        Assert.Null(someone.ParticipantName);
        Assert.Null(someone.Avatar);
        (await client.DeleteAsync($"{Wallets}/{card.Id}")).EnsureSuccessStatusCode();
        Assert.Equal(70, (await client.GetFromJsonAsync<DebtBalances>(Debts))!.Totals.NetMinor);
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"{month}&walletId={card.Id}")).StatusCode);
        Assert.Equal(-70, (await client.GetFromJsonAsync<ReportResponse>(month))!.EndingBalanceMinor);
        (await client.PutAsJsonAsync(Settings, new ReportSettings("USD", 0))).EnsureSuccessStatusCode();
        var dollars = await client.GetFromJsonAsync<DebtBalances>(Debts);
        Assert.Equal(new DebtTotals(0, 5), dollars!.Totals);
        Assert.Equal(-5, Assert.Single(dollars.People).BalanceMinor);
        Assert.Equal("VND", Assert.Single(dollars.OmittedCurrencies));
    }

    [Fact]
    public async Task ExcludedForeignDebtAndLargeBalancesStaySeparateFromOrdinaryCategories()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var usd = await CreateWalletAsync(client, "USD");
        var person = await CreateAsync<ParticipantResponse>(client, Participants, new { name = "Lan" });
        var catalog = (await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true"))!;
        var lend = catalog.Single(c => c.SystemKey == "debt.lend");
        var income = catalog.Single(c => c.SystemKey == "income.other");
        var body = new
        {
            walletId = cash.Id,
            categoryId = lend.Id,
            amountMinor = long.MaxValue,
            participantId = (Guid?)person.Id,
            localDate = Day,
            occurredAt = Instant,
            includeInReports = true
        };
        await CreateAsync<TransactionResponse>(client, Transactions, body);
        await CreateAsync<TransactionResponse>(client, Transactions, body);
        await CreateAsync<TransactionResponse>(client, Transactions, body with { walletId = usd.Id, includeInReports = false });
        await CreateAsync<TransactionResponse>(client, Transactions, body with { categoryId = income.Id, amountMinor = 1 });
        await CreateAsync<TransactionResponse>(client, Transactions, body with { categoryId = income.Id, amountMinor = 2, participantId = null });

        var report = await client.GetFromJsonAsync<ReportResponse>(AllTime);
        Assert.Equal(["USD"], report!.OmittedCurrencies);
        Assert.Equal(3, report.NetMinor);
        Assert.Equal(3, Assert.Single(report.Categories).AmountMinor);
        var total = 2m * long.MaxValue;
        Assert.Equal(total, report.Debt.TheyOweYouMinor);
        Assert.Equal(3 - total, report.EndingBalanceMinor);
        var balances = await client.GetFromJsonAsync<DebtBalances>(Debts);
        Assert.Equal(total, Assert.Single(balances!.People).BalanceMinor);
        Assert.Equal("USD", Assert.Single(balances.OmittedCurrencies));
    }
}
