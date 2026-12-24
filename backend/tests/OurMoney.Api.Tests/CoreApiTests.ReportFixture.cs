using System.Net.Http.Json;
using System.Text.Json;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    private sealed record ActivityFixture(string BaseCurrency, string AsOf, string LocalTime, string Period,
        ActivityEntry[] Transactions, ActivityTransfer Transfer, ActivityExpectations Expected);
    private sealed record ActivityEntry(string Currency, string Category, long AmountMinor, string LocalDate,
        bool IncludeInReports, string? Participant);
    private sealed record ActivityTransfer(string FromCurrency, string ToCurrency, string LocalDate,
        long AmountMinor, long ReceivedAmountMinor, long FeeMinor);
    private sealed record ActivityExpectations(Dictionary<string, long> BalancesMinor,
        Dictionary<string, long> ProjectedBalancesMinor, ExpectedReport Report, ExpectedDebts Debts);
    private sealed record ExpectedReport(string From, string To, long InflowMinor, long OutflowMinor, long NetMinor,
        long OpeningBalanceMinor, long EndingBalanceMinor, long NetIncomeMinor,
        Dictionary<string, long> Categories, ExpectedDebtTotals Debt, string[] OmittedCurrencies);
    private sealed record ExpectedDebtTotals(long TheyOweYouMinor, long YouOweMinor, long NetMinor);
    private sealed record ExpectedDebts(ExpectedPerson[] People, ExpectedDebtTotals Totals, string[] OmittedCurrencies);
    private sealed record ExpectedPerson(string? Participant, long BalanceMinor);

    [Fact]
    public async Task SharedActivitySeparatesWalletBalancesReportActivityAndAllTimeDebt()
    {
        var path = Path.Combine(AppContext.BaseDirectory, "Reports", "activity.json");
        var fixture = JsonSerializer.Deserialize<ActivityFixture>(await File.ReadAllTextAsync(path), JsonSerializerOptions.Web)!;
        var transfer = fixture.Transfer;
        DateTime InstantOn(string day) => DateTimeOffset.Parse($"{day}T{fixture.LocalTime}").UtcDateTime;

        using var client = await SignInAsync();
        var wallets = new Dictionary<string, Guid>();
        foreach (var currency in new[] { transfer.FromCurrency, transfer.ToCurrency })
            wallets.Add(currency, (await CreateWalletAsync(client, currency, currency)).Id);
        var catalog = await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true");
        var categories = catalog!.ToDictionary(c => c.SystemKey!, c => c.Id);
        var people = new Dictionary<string, Guid>();
        foreach (var entry in fixture.Transactions)
        {
            if (entry.Participant is { } name && !people.ContainsKey(name))
                people.Add(name, (await CreateAsync<ParticipantResponse>(client, Participants, new { name })).Id);
            await CreateAsync<TransactionResponse>(client, Transactions, new
            {
                walletId = wallets[entry.Currency],
                categoryId = categories[entry.Category],
                participantId = entry.Participant is null ? (Guid?)null : people[entry.Participant],
                entry.AmountMinor,
                entry.LocalDate,
                occurredAt = InstantOn(entry.LocalDate),
                entry.IncludeInReports
            });
        }
        await CreateAsync<TransactionResponse>(client, Transfers, new
        {
            fromWalletId = wallets[transfer.FromCurrency],
            toWalletId = wallets[transfer.ToCurrency],
            transfer.AmountMinor,
            transfer.ReceivedAmountMinor,
            transfer.FeeMinor,
            transfer.LocalDate,
            occurredAt = InstantOn(transfer.LocalDate)
        });

        var balances = await client.GetFromJsonAsync<WalletResponse[]>($"{Wallets}?asOf={fixture.AsOf}");
        foreach (var (currency, id) in wallets)
        {
            var wallet = Assert.Single(balances!, w => w.Id == id);
            Assert.Equal(fixture.Expected.BalancesMinor[currency], wallet.BalanceMinor);
            Assert.Equal(fixture.Expected.ProjectedBalancesMinor[currency], wallet.ProjectedBalanceMinor);
        }

        var expected = fixture.Expected.Report;
        var report = await client.GetFromJsonAsync<ReportResponse>($"{Reports}?period={fixture.Period}&asOf={fixture.AsOf}");
        Assert.Equal(fixture.BaseCurrency, report!.Currency);
        Assert.Equal(expected.From, report.From!.Value.ToString("yyyy-MM-dd"));
        Assert.Equal(expected.To, report.To!.Value.ToString("yyyy-MM-dd"));
        Assert.Equal(expected.InflowMinor, report.InflowMinor);
        Assert.Equal(expected.OutflowMinor, report.OutflowMinor);
        Assert.Equal(expected.NetMinor, report.NetMinor);
        Assert.Equal(expected.OpeningBalanceMinor, report.OpeningBalanceMinor);
        Assert.Equal(expected.EndingBalanceMinor, report.EndingBalanceMinor);
        Assert.Equal(expected.NetIncomeMinor, report.NetIncomeMinor);
        Assert.Equal(expected.OmittedCurrencies, report.OmittedCurrencies);
        Assert.Equal(expected.Categories.Count, report.Categories.Count);
        foreach (var (key, amount) in expected.Categories)
            Assert.Contains(new CategoryTotal(categories[key], key.Split('.')[0], amount), report.Categories);
        AssertDebtTotals(expected.Debt, report.Debt);
        var future = await client.GetFromJsonAsync<ReportResponse>($"{Reports}?period=future&asOf={fixture.AsOf}");
        Assert.Equal(61000, future!.OpeningBalanceMinor);
        Assert.Equal(61600, future.EndingBalanceMinor);
        Assert.Equal(600, future.NetIncomeMinor);
        Assert.Equal(["USD"], future.OmittedCurrencies);
        var all = await client.GetFromJsonAsync<ReportResponse>(AllTime);
        Assert.Equal(0, all!.OpeningBalanceMinor);
        Assert.Equal(61600, all.EndingBalanceMinor);
        Assert.Equal(61600, all.NetIncomeMinor);
        var quietDay = await client.GetFromJsonAsync<ReportResponse>($"{Reports}?period=day&asOf=2026-01-09");
        Assert.Equal(88700, quietDay!.OpeningBalanceMinor);
        Assert.Equal(88700, quietDay.EndingBalanceMinor);
        Assert.Equal(0, quietDay.NetIncomeMinor);
        Assert.Empty(quietDay.Categories);

        var debts = await client.GetFromJsonAsync<DebtBalances>(Debts);
        var allTime = fixture.Expected.Debts;
        Assert.Equal(fixture.BaseCurrency, debts!.Currency);
        Assert.Equal(allTime.OmittedCurrencies, debts.OmittedCurrencies);
        AssertDebtTotals(allTime.Totals, debts.Totals);
        Assert.Equal(allTime.People.Length, debts.People.Count);
        foreach (var person in allTime.People)
        {
            var actual = Assert.Single(debts.People, p => p.ParticipantName == person.Participant);
            Assert.Equal(person.BalanceMinor, actual.BalanceMinor);
        }
    }

    private static void AssertDebtTotals(ExpectedDebtTotals expected, DebtTotals actual)
    {
        Assert.Equal(expected.TheyOweYouMinor, actual.TheyOweYouMinor);
        Assert.Equal(expected.YouOweMinor, actual.YouOweMinor);
        Assert.Equal(expected.NetMinor, actual.NetMinor);
    }
}
