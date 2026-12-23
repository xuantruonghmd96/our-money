using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Core;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    private const string Transfers = "/api/v1/transfers";
    private const string Day = "2026-12-14";
    private const string Instant = "2026-12-14T05:00:00Z";

    [Fact]
    public async Task DebtDirectionAndReportOverridesSurviveCategoryChanges()
    {
        using var client = await SignInAsync();
        var wallet = await CreateWalletAsync(client);
        var catalog = (await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true"))!;
        var balance = 0;
        foreach (var debt in catalog.Where(c => c.Type == "debt"))
        {
            var item = await CreateAsync<TransactionResponse>(client, Transactions, Entry(wallet.Id, debt.Id));
            var positive = debt.SystemKey is "debt.borrow" or "debt.collect";
            Assert.Equal(positive ? "inflow" : "outflow", item.Direction);
            Assert.False(item.IncludeInReports);
            Assert.False(item.ReportFlagOverridden);
            Assert.Null(item.ParticipantName);
            balance += positive ? 500 : -500;
            Assert.Equal(balance, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
        }

        var lend = catalog.Single(c => c.SystemKey == "debt.lend");
        var income = catalog.Single(c => c.SystemKey == "income.other");
        var entry = await CreateAsync<TransactionResponse>(client, Transactions, Entry(wallet.Id, lend.Id));
        var url = $"{Transactions}/{entry.Id}";
        (await client.PutAsJsonAsync(url, Entry(wallet.Id, income.Id))).EnsureSuccessStatusCode();
        Assert.True((await client.GetFromJsonAsync<TransactionResponse>(url))!.IncludeInReports);
        var manual = new
        {
            walletId = wallet.Id,
            categoryId = lend.Id,
            amountMinor = 100,
            localDate = Day,
            occurredAt = Instant,
            includeInReports = true
        };
        (await client.PutAsJsonAsync(url, manual)).EnsureSuccessStatusCode();
        Assert.Empty((await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.Categories);
        (await client.PutAsJsonAsync(url, manual with { categoryId = income.Id, includeInReports = false })).EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync(url, Entry(wallet.Id, lend.Id))).EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync(url, Entry(wallet.Id, income.Id))).EnsureSuccessStatusCode();
        var edited = await client.GetFromJsonAsync<TransactionResponse>(url);
        Assert.True(edited!.ReportFlagOverridden);
        Assert.False(edited.IncludeInReports);
    }

    [Fact]
    public async Task ParticipantMustBeLiveAndBelongToTheCaller()
    {
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        using var other = await SignInAsync();
        await using var db = api.OpenDatabase();
        var owner = await db.Users.Where(u => u.Email == email).Select(u => u.Id).SingleAsync();
        var person = new Participant { Name = "Minh", OwnerId = owner, ClientUpdatedAt = DateTime.UnixEpoch };
        db.Participants.Add(person);
        await db.SaveChangesAsync();
        var wallet = await CreateWalletAsync(client);
        var foreign = await CreateWalletAsync(other);
        var category = (await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true"))!
            .Single(c => c.SystemKey == "debt.borrow");
        var request = new
        {
            walletId = wallet.Id,
            categoryId = category.Id,
            amountMinor = 10,
            localDate = Day,
            occurredAt = Instant,
            participantId = person.Id
        };
        Assert.Empty((await other.GetFromJsonAsync<ParticipantChoice[]>(Transactions + "/participants"))!);
        Assert.Equal(person.Id, Assert.Single((await client.GetFromJsonAsync<ParticipantChoice[]>(Transactions + "/participants"))!).Id);
        Assert.Equal(HttpStatusCode.NotFound, (await other.PostAsJsonAsync(Transactions, request with { walletId = foreign.Id })).StatusCode);
        var created = await CreateAsync<TransactionResponse>(client, Transactions, request);
        Assert.Equal("Minh", created.ParticipantName);
        person.IsDeleted = true;
        await db.SaveChangesAsync();
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transactions, request)).StatusCode);
        Assert.Null((await client.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{created.Id}"))!.ParticipantName);
    }

    [Fact]
    public async Task AdjustmentUsesBalanceThroughLocalDateAndIgnoresPreferences()
    {
        using var client = await SignInAsync();
        using var other = await SignInAsync();
        var wallet = await CreateWalletAsync(client);
        var income = await SystemCategoryAsync(client, "income.other");
        var expense = await SystemCategoryAsync(client, "expense.other");
        await CreateAsync<TransactionResponse>(client, Transactions, Entry(wallet.Id, income.Id, 250));
        (await client.PutAsJsonAsync($"{Categories}/{expense.Id}", new { hiddenFromCreation = true })).EnsureSuccessStatusCode();
        var url = $"{Wallets}/{wallet.Id}/adjust-balance";
        var request = new { newBalanceMinor = -30, occurredAt = "2026-12-12T05:00:00Z", localDate = "2026-12-12" };
        Assert.Equal(HttpStatusCode.NotFound, (await other.PostAsJsonAsync(url, request)).StatusCode);
        var first = await CreateAsync<TransactionResponse>(client, url, request);
        Assert.Equal(30, first.AmountMinor);
        Assert.Equal(expense.Id, first.CategoryId);
        Assert.Equal("Balance adjustment", first.Note);
        Assert.False(first.IncludeInReports);
        Assert.Equal(220, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(url, request)).StatusCode);
        var second = await CreateAsync<TransactionResponse>(client, url, request with { newBalanceMinor = 0 });
        Assert.Equal(income.Id, second.CategoryId);
        Assert.Equal(30, second.AmountMinor);
        Assert.Equal(250, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task DeletingBothSidesAlsoDeletesFeeButEditsLeaveItAlone(bool fromSender)
    {
        using var client = await SignInAsync();
        using var other = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, name: "Bank");
        var request = new { fromWalletId = cash.Id, toWalletId = bank.Id, amountMinor = 200, feeMinor = 7, occurredAt = Instant, localDate = Day };
        var outgoing = await CreateAsync<TransactionResponse>(client, Transfers, request);
        var send = $"{Transactions}/{outgoing.Id}";
        var receive = $"{Transactions}/{outgoing.PairedTransactionId}";
        var incoming = (await client.GetFromJsonAsync<TransactionResponse>(receive))!;
        Assert.Equal(outgoing.Id, incoming.PairedTransactionId);
        Assert.Equal("Transfer to Bank", outgoing.Note);
        Assert.Equal("Transfer from Cash", incoming.Note);
        Assert.False(outgoing.IncludeInReports);
        Assert.False(incoming.IncludeInReports);
        Assert.Equal(-207, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        Assert.Equal(200, (await GetWalletAsync(client, bank.Id)).BalanceMinor);
        Assert.Equal(7, (await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.OutflowMinor);
        Assert.Equal(HttpStatusCode.NotFound, (await other.GetAsync(receive + "/impact")).StatusCode);
        var impact = (await client.GetFromJsonAsync<TransactionImpact>(receive + "/impact"))!;
        Assert.Equal(2, impact.TransactionCount);
        Assert.Equal(new[] { bank.Id, cash.Id }, impact.WalletIds);
        Assert.Equal(HttpStatusCode.Conflict, (await client.DeleteAsync(send)).StatusCode);
        Assert.Equal(HttpStatusCode.Conflict, (await client.PutAsJsonAsync(receive, Entry(bank.Id, incoming.CategoryId))).StatusCode);
        var edit = new
        {
            walletId = bank.Id,
            categoryId = incoming.CategoryId,
            amountMinor = 150,
            occurredAt = Instant,
            localDate = Day,
            note = incoming.Note,
            includeInReports = true,
            applyToPair = true
        };
        (await client.PutAsJsonAsync(receive, edit)).EnsureSuccessStatusCode();
        var revised = (await client.GetFromJsonAsync<TransactionResponse>(send))!;
        Assert.Equal(150, revised.AmountMinor);
        Assert.True(revised.IncludeInReports);
        Assert.Equal(outgoing.Note, revised.Note);
        (await client.PutAsJsonAsync(receive, edit with { includeInReports = false, applyToPair = false })).EnsureSuccessStatusCode();
        Assert.True((await client.GetFromJsonAsync<TransactionResponse>(send))!.IncludeInReports);
        var fee = Assert.Single((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!,
            t => t.Id != outgoing.Id && t.Id != incoming.Id);
        Assert.True(fee.IncludeInReports);
        Assert.Equal(7, fee.AmountMinor);
        Assert.Equal("Transfer fee from Cash to Bank", fee.Note);
        Assert.Equal((await SystemCategoryAsync(client, "expense.other")).Id, fee.CategoryId);
        var target = fromSender ? send : receive;
        Assert.Equal(HttpStatusCode.NotFound, (await other.DeleteAsync(target + "?applyToPair=true")).StatusCode);
        var deletion = (await client.GetFromJsonAsync<TransactionImpact>(target + "/impact?deleting=true"))!;
        Assert.Null(impact.FeeMinor);
        Assert.Equal(3, deletion.TransactionCount);
        Assert.Equal(7, deletion.FeeMinor);
        Assert.Equal(cash.Id, deletion.FeeWalletId);
        Assert.Equal(2, deletion.WalletIds.Length);
        (await client.DeleteAsync(target + "?applyToPair=true")).EnsureSuccessStatusCode();
        Assert.Empty((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!);
        Assert.Equal(0, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        Assert.Equal(0, (await GetWalletAsync(client, bank.Id)).BalanceMinor);
        Assert.Equal(0, (await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND"))!.OutflowMinor);
        await using var db = api.OpenDatabase();
        var deleted = await db.Transactions.IgnoreQueryFilters().SingleAsync(t => t.Id == fee.Id);
        Assert.True(deleted.IsDeleted);
        Assert.Equal(fee.AmountMinor, deleted.AmountMinor);
        Assert.Equal(fee.Note, deleted.Note);
    }

    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public async Task OnlyTheLastSideRemovesItsLinkedFee(bool senderFirst)
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, name: "Bank");
        var request = new { fromWalletId = cash.Id, toWalletId = bank.Id, amountMinor = 200, feeMinor = 7, occurredAt = Instant, localDate = Day };
        var outgoing = await CreateAsync<TransactionResponse>(client, Transfers, request);
        var send = $"{Transactions}/{outgoing.Id}";
        var receive = $"{Transactions}/{outgoing.PairedTransactionId}";
        var fee = Assert.Single((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!, t => t.AmountMinor == 7);
        // A pre-existing, unlinked expense can look identical to an automatically generated fee.
        var unrelated = await CreateAsync<TransactionResponse>(client, Transactions, new
        {
            fee.WalletId,
            fee.CategoryId,
            fee.AmountMinor,
            fee.Note,
            fee.OccurredAt,
            fee.LocalDate
        });

        var first = senderFirst ? send : receive;
        var last = senderFirst ? receive : send;
        (await client.DeleteAsync(first + "?applyToPair=false")).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync($"{Transactions}/{fee.Id}")).StatusCode);
        Assert.Equal(senderFirst ? -14 : -214, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        var preview = (await client.GetFromJsonAsync<TransactionImpact>(last + "/impact?deleting=true"))!;
        Assert.Equal(2, preview.TransactionCount);
        Assert.Null(preview.PairedAmountMinor);
        Assert.Equal(7, preview.FeeMinor);
        Assert.Equal(cash.Id, preview.FeeWalletId);
        Assert.Equal(HttpStatusCode.Conflict, (await client.DeleteAsync(last + "?applyToPair=false")).StatusCode);
        Assert.Equal(senderFirst ? new[] { bank.Id, cash.Id } : new[] { cash.Id }, preview.WalletIds);
        (await client.DeleteAsync(last)).EnsureSuccessStatusCode();
        Assert.Equal(unrelated.Id, Assert.Single((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!).Id);
        Assert.Equal(-7, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        Assert.Equal(0, (await GetWalletAsync(client, bank.Id)).BalanceMinor);
    }

    [Fact]
    public async Task PreviouslyDeletedFeeDoesNotBlockTransferDeletion()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, name: "Bank");
        var outgoing = await CreateAsync<TransactionResponse>(client, Transfers, new
        {
            fromWalletId = cash.Id,
            toWalletId = bank.Id,
            amountMinor = 200,
            feeMinor = 7,
            occurredAt = Instant,
            localDate = Day
        });
        var fee = Assert.Single((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!, t => t.AmountMinor == 7);
        (await client.DeleteAsync($"{Transactions}/{fee.Id}")).EnsureSuccessStatusCode();
        var target = $"{Transactions}/{outgoing.Id}";
        var preview = (await client.GetFromJsonAsync<TransactionImpact>(target + "/impact?deleting=true"))!;
        Assert.Equal(2, preview.TransactionCount);
        Assert.Null(preview.FeeMinor);
        Assert.Equal(-200, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        (await client.DeleteAsync(target + "?applyToPair=true")).EnsureSuccessStatusCode();
        Assert.Empty((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!);
    }

    [Fact]
    public async Task CrossCurrencyTransfersAreAtomicAndKeepDestinationPerSourceRate()
    {
        using var client = await SignInAsync();
        using var other = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, "USD", "Bank");
        var foreign = await CreateWalletAsync(other);
        var request = new
        {
            fromWalletId = cash.Id,
            toWalletId = bank.Id,
            amountMinor = 25000,
            receivedAmountMinor = (long?)100,
            occurredAt = Instant,
            localDate = Day
        };
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transfers, request with { toWalletId = foreign.Id })).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(Transfers, request with { toWalletId = cash.Id })).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(Transfers, request with { receivedAmountMinor = null })).StatusCode);
        Assert.Empty((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!);
        var outgoing = await CreateAsync<TransactionResponse>(client, Transfers, request);
        Assert.Equal(0.00004m, outgoing.TransferRate);
        var send = $"{Transactions}/{outgoing.Id}";
        var receive = $"{Transactions}/{outgoing.PairedTransactionId}";
        var incoming = (await client.GetFromJsonAsync<TransactionResponse>(receive))!;
        var edit = new
        {
            walletId = bank.Id,
            categoryId = incoming.CategoryId,
            amountMinor = 200,
            pairedAmountMinor = (long?)40000,
            occurredAt = Instant,
            localDate = Day,
            applyToPair = true
        };
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PutAsJsonAsync(receive, edit with { pairedAmountMinor = null })).StatusCode);
        Assert.Equal(100, (await GetWalletAsync(client, bank.Id)).BalanceMinor);
        (await client.PutAsJsonAsync(receive, edit)).EnsureSuccessStatusCode();
        Assert.Equal(0.00005m, (await client.GetFromJsonAsync<TransactionResponse>(send))!.TransferRate);
        Assert.Equal(-40000, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        Assert.Equal(outgoing.Note, (await client.GetFromJsonAsync<TransactionResponse>(send))!.Note);
        Assert.Equal(incoming.Note, (await client.GetFromJsonAsync<TransactionResponse>(receive))!.Note);
        (await client.PutAsJsonAsync(receive, edit with
        {
            amountMinor = 300,
            pairedAmountMinor = null,
            applyToPair = false
        })).EnsureSuccessStatusCode();
        var sender = (await client.GetFromJsonAsync<TransactionResponse>(send))!;
        Assert.Equal(40000, sender.AmountMinor);
        Assert.Equal(0.000075m, sender.TransferRate);
        (await client.DeleteAsync(send + "?applyToPair=false")).EnsureSuccessStatusCode();
        Assert.Null((await client.GetFromJsonAsync<TransactionResponse>(receive))!.PairedTransactionId);
        Assert.Equal(300, (await GetWalletAsync(client, bank.Id)).BalanceMinor);
        (await client.DeleteAsync(receive)).EnsureSuccessStatusCode();
    }

    [Fact]
    public async Task TransferRejectsInvalidWalletsAndFeesAndHidesDeletedCounterpart()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, name: "Bank");
        var request = new
        {
            fromWalletId = cash.Id,
            toWalletId = bank.Id,
            amountMinor = 120,
            receivedAmountMinor = 120,
            feeMinor = 5,
            localDate = Day,
            occurredAt = Instant
        };
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(Transfers, request with { feeMinor = 0 })).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await client.PostAsJsonAsync(Transfers, request with { receivedAmountMinor = 110 })).StatusCode);
        var bankUrl = $"{Wallets}/{bank.Id}";
        (await client.PutAsJsonAsync(bankUrl, new { bank.Name, isArchived = true })).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transfers, request)).StatusCode);
        Assert.Empty((await client.GetFromJsonAsync<TransactionResponse[]>(Transactions))!);
        (await client.PutAsJsonAsync(bankUrl, new { bank.Name, isArchived = false })).EnsureSuccessStatusCode();

        var sent = await SystemCategoryAsync(client, "expense.sent_money");
        (await client.PutAsJsonAsync($"{Categories}/{sent.Id}", new { hiddenFromCreation = true, walletIds = new[] { bank.Id } })).EnsureSuccessStatusCode();
        var outgoing = await CreateAsync<TransactionResponse>(client, Transfers, request);
        Assert.Equal(sent.Id, outgoing.CategoryId);
        (await client.DeleteAsync(bankUrl)).EnsureSuccessStatusCode();
        var url = $"{Transactions}/{outgoing.Id}";
        Assert.Null((await client.GetFromJsonAsync<TransactionResponse>(url))!.PairedTransactionId);
        var impact = (await client.GetFromJsonAsync<TransactionImpact>(url + "/impact?deleting=true"))!;
        Assert.Equal(1, impact.TransactionCount);
        Assert.Equal(cash.Id, Assert.Single(impact.WalletIds));
        Assert.Equal(HttpStatusCode.Conflict, (await client.DeleteAsync(url + "?applyToPair=true")).StatusCode);
        Assert.Equal(-125, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
    }
}
