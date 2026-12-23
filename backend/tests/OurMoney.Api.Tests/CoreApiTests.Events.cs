using System.Net;
using System.Net.Http.Json;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    private const string Events = "/api/v1/events";
    private const string Participants = "/api/v1/participants";

    [Fact]
    public async Task EventAndParticipantChangesPreserveTransactionHistory()
    {
        using var client = await SignInAsync();
        var trip = await CreateAsync<EventResponse>(client, Events,
            new { name = " Trip ", icon = "basic.calendar", startDate = Day, note = "Hotel" });
        Assert.Equal("Trip", trip.Name);
        Assert.Equal("Hotel", trip.Note);
        Assert.Empty(trip.Totals);
        var person = await CreateAsync<ParticipantResponse>(client, Participants, new { name = " Lan ", avatar = "basic.wallet" });
        var second = await CreateAsync<ParticipantResponse>(client, Participants, new { name = "An" });
        Assert.Equal("Lan", person.Name);
        var picker = await client.GetFromJsonAsync<ParticipantChoice[]>(Transactions + "/participants");
        Assert.Equal([second.Id, person.Id], picker!.Select(p => p.Id));
        Assert.Equal([second.Id, person.Id], (await client.GetFromJsonAsync<ParticipantResponse[]>(Participants))!.Select(p => p.Id));

        var wallet = await CreateWalletAsync(client);
        var expense = await CreateExpenseAsync(client);
        var body = new
        {
            walletId = wallet.Id,
            categoryId = expense.Id,
            amountMinor = 500,
            occurredAt = Instant,
            localDate = Day,
            eventId = (Guid?)trip.Id,
            participantId = (Guid?)person.Id
        };
        var item = await CreateAsync<TransactionResponse>(client, Transactions, body);
        var url = $"{Transactions}/{item.Id}";
        var tripUrl = $"{Events}/{trip.Id}";
        var personUrl = $"{Participants}/{person.Id}";
        Assert.Equal(trip.Name, item.EventName);
        (await client.PutAsJsonAsync(url, body with { eventId = null, participantId = null })).EnsureSuccessStatusCode();
        var cleared = await client.GetFromJsonAsync<TransactionResponse>(url);
        Assert.Null(cleared!.EventId);
        Assert.Null(cleared.ParticipantId);
        (await client.PutAsJsonAsync(url, body)).EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync(personUrl, new { name = "Hoa" })).EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync(tripUrl, new { name = "Party", icon = "basic.calendar" })).EnsureSuccessStatusCode();
        Assert.Null((await client.GetFromJsonAsync<EventResponse>(tripUrl))!.StartDate);
        Assert.Equal(person.Avatar, (await client.GetFromJsonAsync<ParticipantResponse>(personUrl))!.Avatar);
        var renamed = await client.GetFromJsonAsync<TransactionResponse>(url);
        Assert.Equal("Party", renamed!.EventName);
        Assert.Equal("Hoa", renamed.ParticipantName);

        foreach (var path in new[] { personUrl, tripUrl })
        {
            var impact = await client.GetFromJsonAsync<ReferenceImpact>(path + "/impact");
            Assert.Equal(1, impact!.TransactionCount);
            Assert.Equal(wallet.Id, Assert.Single(impact.WalletIds));
            Assert.Equal(HttpStatusCode.NoContent, (await client.DeleteAsync(path)).StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync(path)).StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync(path + "/impact")).StatusCode);
        }
        Assert.Empty((await client.GetFromJsonAsync<EventResponse[]>(Events))!);
        Assert.Equal(second.Id, Assert.Single((await client.GetFromJsonAsync<ParticipantChoice[]>(Transactions + "/participants"))!).Id);
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transactions, body with { participantId = null })).StatusCode);
        (await client.PutAsJsonAsync(url, Entry(wallet.Id, expense.Id))).EnsureSuccessStatusCode();
        var history = await client.GetFromJsonAsync<TransactionResponse>(url);
        Assert.Equal(trip.Id, history!.EventId);
        Assert.Equal(person.Id, history.ParticipantId);
        Assert.Null(history.EventName);
        Assert.Null(history.ParticipantName);
        Assert.Equal(-500m, (await GetWalletAsync(client, wallet.Id)).BalanceMinor);
    }

    [Fact]
    public async Task EventTotalsAreSignedWideAndSeparatedByCurrency()
    {
        using var client = await SignInAsync();
        var trip = await CreateAsync<EventResponse>(client, Events, new { name = "Trip", icon = "basic.calendar" });
        var vnd = await CreateWalletAsync(client);
        var usd = await CreateWalletAsync(client, "USD");
        var categories = await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true");
        Task<TransactionResponse> Add(Guid walletId, string key, long amountMinor) =>
            CreateAsync<TransactionResponse>(client, Transactions, new
            {
                walletId,
                categoryId = categories!.Single(c => c.SystemKey == key).Id,
                amountMinor,
                occurredAt = Instant,
                localDate = Day,
                includeInReports = false,
                eventId = trip.Id
            });
        await Add(vnd.Id, "debt.borrow", long.MaxValue);
        await Add(vnd.Id, "income.other", 2);
        await Add(vnd.Id, "expense.other", 1);
        await Add(usd.Id, "debt.repay", 10);
        var deleted = await Add(usd.Id, "income.other", 1);
        (await client.DeleteAsync($"{Transactions}/{deleted.Id}")).EnsureSuccessStatusCode();
        var summary = Assert.Single((await client.GetFromJsonAsync<EventResponse[]>(Events))!);
        Assert.Equal([new EventTotal("USD", -10), new EventTotal("VND", (decimal)long.MaxValue + 1)], summary.Totals);
        (await client.DeleteAsync($"{Wallets}/{vnd.Id}")).EnsureSuccessStatusCode();
        var visible = await client.GetFromJsonAsync<EventResponse>($"{Events}/{trip.Id}");
        Assert.Equal(new EventTotal("USD", -10), Assert.Single(visible!.Totals));
    }

    [Fact]
    public async Task EventAndParticipantEndpointsValidateAndIsolateAccounts()
    {
        using var owner = await SignInAsync();
        using var other = await SignInAsync();
        var request = new { name = "Trip", icon = "basic.calendar" };
        Assert.Equal(HttpStatusCode.BadRequest, (await owner.PostAsJsonAsync(Events, request with { icon = "missing" })).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await owner.PostAsJsonAsync(Participants, new { name = " " })).StatusCode);
        Assert.Equal(HttpStatusCode.BadRequest, (await owner.PostAsJsonAsync(Participants, new { name = "Hoa", avatar = "missing" })).StatusCode);
        var trip = await CreateAsync<EventResponse>(owner, Events, request);
        var person = await CreateAsync<ParticipantResponse>(owner, Participants, new { name = "Hoa" });
        Assert.Empty((await other.GetFromJsonAsync<EventResponse[]>(Events))!);
        Assert.Empty((await other.GetFromJsonAsync<ParticipantResponse[]>(Participants))!);
        foreach (var path in new[] { $"{Events}/{trip.Id}", $"{Participants}/{person.Id}" })
        {
            Assert.Equal(HttpStatusCode.NotFound, (await other.GetAsync(path)).StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, (await other.GetAsync(path + "/impact")).StatusCode);
            object edit = path.StartsWith(Events) ? request : new { name = "An" };
            Assert.Equal(HttpStatusCode.NotFound, (await other.PutAsJsonAsync(path, edit)).StatusCode);
            Assert.Equal(HttpStatusCode.NotFound, (await other.DeleteAsync(path)).StatusCode);
        }
        var wallet = await CreateWalletAsync(other);
        var category = await CreateExpenseAsync(other);
        var response = await other.PostAsJsonAsync(Transactions, new
        {
            walletId = wallet.Id,
            categoryId = category.Id,
            amountMinor = 1,
            occurredAt = Instant,
            localDate = Day,
            eventId = trip.Id
        });
        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }
}
