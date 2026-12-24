using System.Net.Http.Json;
using System.Text.Json;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    [Fact]
    public async Task WalletExclusionsScopeAggregateTransactionsAndReports()
    {
        using var client = await SignInAsync();
        const string before = "2026-11-30";
        var cash = await CreateAsync<WalletResponse>(client, Wallets,
            new { name = "Cash", currency = "VND", openingBalanceMinor = 100, localDate = before });
        var card = await CreateAsync<WalletResponse>(client, Wallets, new
        {
            name = "Card",
            currency = "VND",
            type = "credit",
            excludeFromTotal = true,
            openingBalanceMinor = -400,
            localDate = before
        });
        await CreateAsync<WalletResponse>(client, Wallets, new
        {
            name = "Dollars",
            currency = "USD",
            excludeFromTotal = true,
            openingBalanceMinor = 100,
            localDate = before
        });
        Assert.False((await client.GetFromJsonAsync<JsonElement>($"{Wallets}/{cash.Id}")).GetProperty("excludeFromTotal").GetBoolean());
        (await client.PutAsJsonAsync($"{Wallets}/{card.Id}", new { name = "Reserve" })).EnsureSuccessStatusCode();
        Assert.True((await client.GetFromJsonAsync<JsonElement>($"{Wallets}/{card.Id}")).GetProperty("excludeFromTotal").GetBoolean());

        var expense = await SystemCategoryAsync(client, "expense.other");
        await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, expense.Id, 20));
        await CreateAsync<TransactionResponse>(client, Transactions, Entry(card.Id, expense.Id, 30));
        var transfer = await CreateAsync<TransactionResponse>(client, "/api/v1/transfers", new
        {
            fromWalletId = cash.Id,
            toWalletId = card.Id,
            amountMinor = 25,
            feeMinor = 5,
            localDate = Day,
            occurredAt = Instant
        });
        await CreateAsync<TransactionResponse>(client, Transactions, new
        {
            walletId = card.Id,
            categoryId = expense.Id,
            amountMinor = 15,
            localDate = "2027-01-02",
            occurredAt = "2027-01-02T05:00:00Z"
        });

        var entries = (await client.GetFromJsonAsync<TransactionResponse[]>($"{Transactions}{December}&respectWalletExclusions=true"))!;
        Assert.Equal(3, entries.Length);
        Assert.All(entries, entry => Assert.Equal(cash.Id, entry.WalletId));
        Assert.Contains(entries, entry => entry.Id == transfer.Id && entry.PairedTransactionId is not null);
        var direct = (await client.GetFromJsonAsync<TransactionResponse[]>(
            $"{Transactions}{December}&respectWalletExclusions=true&walletId={card.Id}"))!;
        Assert.Equal(2, direct.Length);
        Assert.Contains(direct, entry => entry.Id == transfer.PairedTransactionId);
        Assert.Equal(5, (await client.GetFromJsonAsync<TransactionResponse[]>(Transactions + December))!.Length);

        var report = (await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!;
        Assert.Equal(100, report.OpeningBalanceMinor);
        Assert.Equal(50, report.EndingBalanceMinor);
        Assert.Equal(25, report.OutflowMinor);
        Assert.Empty(report.OmittedCurrencies);
        Assert.Equal(25, Assert.Single(report.Categories).AmountMinor);
        var cardReport = (await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&walletId={card.Id}"))!;
        Assert.Equal(-400, cardReport.OpeningBalanceMinor);
        Assert.Equal(-405, cardReport.EndingBalanceMinor);
        Assert.Equal(30, cardReport.OutflowMinor);
        var future = (await client.GetFromJsonAsync<ReportResponse>($"{Reports}?period=future&asOf=2026-12-31"))!;
        Assert.Equal(50, future.OpeningBalanceMinor);
        Assert.Equal(50, future.EndingBalanceMinor);
        Assert.Empty(future.Categories);
        var cardBalance = await GetWalletAsync(client, card.Id);
        Assert.Equal(-405, cardBalance.BalanceMinor);
        Assert.Equal(-420, cardBalance.ProjectedBalanceMinor);

        (await client.PutAsJsonAsync($"{Wallets}/{card.Id}", new { name = "Reserve", excludeFromTotal = false }))
            .EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync($"{Wallets}/{cash.Id}", new { name = "Cash", excludeFromTotal = true }))
            .EnsureSuccessStatusCode();
        var restored = (await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!;
        Assert.Equal(cardReport.OpeningBalanceMinor, restored.OpeningBalanceMinor);
        Assert.Equal(cardReport.EndingBalanceMinor, restored.EndingBalanceMinor);
        Assert.Equal(cardReport.OutflowMinor, restored.OutflowMinor);
    }
}
