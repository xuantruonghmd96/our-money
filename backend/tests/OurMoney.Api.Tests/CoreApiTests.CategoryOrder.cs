using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    [Fact]
    public async Task CategoryArrangementIsPersonalAndSavesTheFinalHierarchyAtomically()
    {
        using var alice = await SignInAsync();
        using var bob = await SignInAsync();
        var shared = await SystemCategoryAsync(alice, "expense.other");
        var bobRank = (await SystemCategoryAsync(bob, "expense.other")).SortOrder;
        Assert.True(bobRank > 0);
        var parent = await CreateAsync<CategoryResponse>(alice, Categories, new { type = "expense", name = "Parent" });
        var child = await CreateAsync<CategoryResponse>(alice, Categories, new { type = "expense", name = "Child", parentId = parent.Id });
        var foreign = await CreateAsync<CategoryResponse>(bob, Categories, new { type = "expense", name = "Private" });
        var path = $"{Categories}/order";

        await AssertFieldErrorAsync(await alice.PutAsJsonAsync(path,
            new CategoryArrangementRequest([foreign.Id], [])), "orderedIds");
        await AssertFieldErrorAsync(await alice.PutAsJsonAsync(path,
            new CategoryArrangementRequest([shared.Id, parent.Id], [new(shared.Id, parent.Id)])), "parentId");
        await AssertFieldErrorAsync(await alice.PutAsJsonAsync(path,
            new CategoryArrangementRequest([parent.Id, shared.Id], [new(parent.Id, shared.Id)])), "parentId");

        var arrangement = new CategoryArrangementRequest([shared.Id, parent.Id, child.Id],
            [new(parent.Id, shared.Id), new(child.Id, null)]);
        Assert.Equal(HttpStatusCode.NoContent, (await alice.PutAsJsonAsync(path, arrangement)).StatusCode);

        var rows = (await alice.GetFromJsonAsync<CategoryResponse[]>(Categories))!;
        Assert.Equal(0, rows.Single(row => row.Id == shared.Id).SortOrder);
        Assert.Equal(shared.Id, rows.Single(row => row.Id == parent.Id).ParentId);
        Assert.Null(rows.Single(row => row.Id == child.Id).ParentId);
        var ranked = (await alice.GetFromJsonAsync<CategoryResponse[]>($"{Categories}?includeDebt=true"))!;
        Assert.Equal(["debt.lend", "debt.collect", "debt.borrow", "debt.repay"],
            ranked.Where(row => row.Type == "debt").OrderBy(row => row.SortOrder).Select(row => row.SystemKey));
        Assert.Equal(bobRank, (await SystemCategoryAsync(bob, "expense.other")).SortOrder);
    }

    [Fact]
    public async Task OfflineCategoryArrangementPushesAndPullsWithExistingPreferences()
    {
        using var client = await SyncClientAsync();
        var parent = await SystemCategoryAsync(client, "expense.other");
        var child = await CreateAsync<CategoryResponse>(client, Categories, new { type = "expense", name = "Custom" });
        var snapshot = await client.GetFromJsonAsync<JsonElement>(SyncPull);
        var preferencesRow = snapshot.GetProperty("rows").EnumerateArray()
            .Single(row => row.GetProperty("entity").GetString() == "preferences");
        var account = preferencesRow.GetProperty("id").GetGuid();
        var initialOrder = preferencesRow.GetProperty("data").GetProperty("categoryOrder").Deserialize<Guid[]>()!;
        var categories = (await client.GetFromJsonAsync<CategoryResponse[]>($"{Categories}?includeDebt=true"))!;
        Assert.Equal(categories.Where(row => row.SystemKey is not null).OrderBy(row => row.SortOrder).Select(row => row.Id),
            initialOrder);
        Guid[] expectedOrder = [parent.Id, child.Id, .. initialOrder.Where(id => id != parent.Id)];
        var before = api.Clock.Now;
        try
        {
            api.Clock.Now = before.AddSeconds(5);
            var saved = Change("preferences", account, new
            {
                baseCurrency = "USD",
                weekStartsOn = 0,
                language = "vi",
                categoryArrangement = new CategoryArrangementRequest([parent.Id, child.Id], [new(child.Id, parent.Id)])
            }, time: before.AddSeconds(1));
            Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client, saved))));
            Assert.Equal("unchanged", Status(Assert.Single(await PushAsync(client, saved))));
            var invalid = Change("preferences", account, new
            {
                baseCurrency = "USD",
                weekStartsOn = 0,
                language = "vi",
                categoryArrangement = new CategoryArrangementRequest([child.Id, parent.Id], [new(parent.Id, child.Id)])
            }, time: before.AddSeconds(2));
            Assert.Equal("rejected", Status(Assert.Single(await PushAsync(client, invalid))));

            var prefs = (await PullRowAsync(client, account)).GetProperty("data");
            Assert.Equal(expectedOrder, prefs.GetProperty("categoryOrder").Deserialize<Guid[]>());
            Assert.Equal("VND", prefs.GetProperty("baseCurrency").GetString());
            Assert.Equal(parent.Id, (await PullRowAsync(client, child.Id)).GetProperty("data").GetProperty("parentId").GetGuid());

            var combined = Change("preferences", account, new
            {
                baseCurrency = "USD",
                weekStartsOn = 0,
                language = "vi",
                applyReportingSettings = true,
                categoryArrangement = new CategoryArrangementRequest([parent.Id, child.Id], [])
            }, time: before.AddSeconds(2));
            Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client, combined))));
            var combinedPreferences = (await PullRowAsync(client, account)).GetProperty("data");
            Assert.Equal("USD", combinedPreferences.GetProperty("baseCurrency").GetString());
            Assert.Equal(0, combinedPreferences.GetProperty("weekStartsOn").GetInt32());

            var olderClient = Change("preferences", account, new { baseCurrency = "USD", weekStartsOn = 0, language = "vi" },
                time: before.AddSeconds(3));
            Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client, olderClient))));
            Assert.Equal(expectedOrder, (await PullRowAsync(client, account)).GetProperty("data")
                .GetProperty("categoryOrder").Deserialize<Guid[]>());
        }
        finally
        {
            api.Clock.Now = before;
        }
    }
}
