using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    [Fact]
    public async Task CategoryManagementListsLockedDebtAndEnforcesTwoLevels()
    {
        using var client = await SignInAsync();
        var catalog = (await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true"))!;
        var debts = catalog.Where(c => c.Type == "debt").ToArray();
        Assert.Equal(4, debts.Length);
        Assert.All(debts, c => { Assert.NotNull(c.SystemKey); Assert.Null(c.ParentId); Assert.Null(c.WalletIds); });
        var root = await CreateExpenseAsync(client);
        var food = catalog.Single(c => c.SystemKey == "expense.food_and_drink");
        var child = await CreateAsync<CategoryResponse>(client, Categories, new
        {
            name = "Lunch",
            type = "expense",
            parentId = root.Id,
            icon = "basic.wallet"
        });
        Assert.Equal(root.Id, child.ParentId);
        var url = $"{Categories}/{root.Id}";
        foreach (var parentId in new[] { root.Id, child.Id, debts[0].Id, food.Id })
            await AssertFieldErrorAsync(await client.PutAsJsonAsync(url, new { name = "Bad", parentId }), "parentId");
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Categories,
            new { type = "income", name = "Bad", parentId = food.Id }), "parentId");
        await AssertFieldErrorAsync(await client.PostAsJsonAsync(Categories,
            new { type = "expense", name = "Bad", parentId = child.Id }), "parentId");
        await AssertFieldErrorAsync(await client.PutAsJsonAsync(url, new { name = "Bad", icon = "unknown" }), "icon");
        Assert.Equal(1, (await client.GetFromJsonAsync<CategoryImpact>(url + "/impact"))!.ChildCount);
        (await client.DeleteAsync(url)).EnsureSuccessStatusCode();
        var path = $"{Categories}/{child.Id}";
        Assert.Null((await client.GetFromJsonAsync<CategoryResponse>(path))!.ParentId);
        var moved = await client.PutAsJsonAsync(path, new { name = "Lunch", parentId = food.Id });
        Assert.Equal(food.Id, (await moved.Content.ReadFromJsonAsync<CategoryResponse>())!.ParentId);
        var renamed = await client.PutAsJsonAsync(path, new { name = "Dinner" });
        Assert.Equal(child with { Name = "Dinner", ParentId = food.Id }, await renamed.Content.ReadFromJsonAsync<CategoryResponse>());
        var detached = await client.PutAsJsonAsync(path, new { name = "Dinner", parentId = (Guid?)null });
        Assert.Null((await detached.Content.ReadFromJsonAsync<CategoryResponse>())!.ParentId);
    }

    [Fact]
    public async Task WalletSelectionsRestrictNewEntriesAndMovesButKeepHistoryEditable()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var bank = await CreateWalletAsync(client, name: "Bank");
        var category = await CreateAsync<CategoryResponse>(client, Categories,
            new { name = "Lunch", type = "expense", walletIds = new[] { cash.Id } });
        Assert.Equal(cash.Id, Assert.Single(category.WalletIds!));
        var path = $"{Categories}/{category.Id}";
        var entry = Entry(cash.Id, category.Id);
        var item = await CreateAsync<TransactionResponse>(client, Transactions, entry);
        var bankEntry = Entry(bank.Id, category.Id);
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transactions, bankEntry)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await client.PutAsJsonAsync($"{Transactions}/{item.Id}", bankEntry)).StatusCode);
        (await client.PutAsJsonAsync(path, new { name = "Lunch", walletIds = new[] { bank.Id } })).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transactions, entry)).StatusCode);
        (await client.PutAsJsonAsync($"{Transactions}/{item.Id}", Entry(cash.Id, category.Id, 123))).EnsureSuccessStatusCode();
        (await client.PostAsJsonAsync(Transactions, bankEntry)).EnsureSuccessStatusCode();
        (await client.PutAsJsonAsync(path, new { name = "Lunch", walletIds = (Guid[]?)null })).EnsureSuccessStatusCode();
        Assert.Null((await client.GetFromJsonAsync<CategoryResponse>(path))!.WalletIds);
        (await client.PostAsJsonAsync(Transactions, entry)).EnsureSuccessStatusCode();
        await using var db = api.OpenDatabase();
        var assignments = await db.CategoryWallets.IgnoreQueryFilters().Where(a => a.CategoryId == category.Id).ToListAsync();
        Assert.Equal(2, assignments.Count);
        Assert.All(assignments, a => Assert.True(a.IsDeleted));
    }

    [Fact]
    public async Task ParentMergeAndDeletionPreserveChildHistoryAndCloseOnlySourceAssignments()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var walletIds = new[] { cash.Id };
        var source = await CreateAsync<CategoryResponse>(client, Categories, new { name = "Pay", type = "income", walletIds });
        var child = await CreateAsync<CategoryResponse>(client, Categories,
            new { name = "Bonus", type = "income", parentId = source.Id, walletIds });
        var target = await CreateAsync<CategoryResponse>(client, Categories, new { name = "Work", type = "income", walletIds });
        var direct = await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, source.Id));
        var nested = await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, child.Id));
        var path = $"{Categories}/{source.Id}";
        Assert.Equal(HttpStatusCode.Conflict, (await client.DeleteAsync(path)).StatusCode);
        (await client.PostAsJsonAsync(path + "/merge", new { destinationId = target.Id })).EnsureSuccessStatusCode();
        var impact = await client.GetFromJsonAsync<CategoryImpact>(path + "/impact");
        Assert.Equal(0, impact!.TransactionCount);
        Assert.Equal(1, impact.ChildCount);
        (await client.DeleteAsync(path)).EnsureSuccessStatusCode();
        Assert.Equal(direct with { CategoryId = target.Id }, await client.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{direct.Id}"));
        Assert.Equal(nested, await client.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{nested.Id}"));
        var promoted = (await client.GetFromJsonAsync<CategoryResponse>($"{Categories}/{child.Id}"))!;
        Assert.Null(promoted.ParentId);
        Assert.Equal(walletIds, promoted.WalletIds);
        await using var db = api.OpenDatabase();
        var removed = await db.CategoryWallets.IgnoreQueryFilters().SingleAsync(a => a.CategoryId == source.Id);
        Assert.True(removed.IsDeleted);
        Assert.Equal(cash.Id, removed.WalletId);
    }

    [Fact]
    public async Task CategoryOperationsRespectAccountBoundaries()
    {
        using var alice = await SignInAsync();
        using var bob = await SignInAsync();
        var wallet = await CreateWalletAsync(alice);
        var source = await CreateExpenseAsync(alice);
        var target = await CreateExpenseAsync(bob);
        var path = $"{Categories}/{source.Id}";
        await AssertFieldErrorAsync(await bob.PostAsJsonAsync(Categories,
            new { type = "expense", name = "X", walletIds = new[] { wallet.Id } }), "walletIds");
        await AssertFieldErrorAsync(await bob.PostAsJsonAsync(Categories,
            new { type = "expense", name = "X", parentId = source.Id }), "parentId");
        Assert.Equal(HttpStatusCode.NotFound, (await bob.GetAsync(path + "/impact")).StatusCode);
        var merge = new { destinationId = target.Id };
        Assert.Equal(HttpStatusCode.NotFound, (await alice.PostAsJsonAsync(path + "/merge", merge)).StatusCode);
        Assert.Equal(HttpStatusCode.NotFound, (await bob.PostAsJsonAsync(path + "/merge", merge)).StatusCode);
    }

    [Fact]
    public async Task MergeChecksAllWalletsMovesOnlyLiveReferencesAndPreservesSource()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var hidden = await CreateWalletAsync(client, name: "Hidden");
        var source = await CreateExpenseAsync(client);
        var limited = await CreateAsync<CategoryResponse>(client, Categories,
            new { name = "Cash only", type = "expense", walletIds = new[] { cash.Id } });
        var other = await SystemCategoryAsync(client, "expense.other");
        var income = await SystemCategoryAsync(client, "income.other");
        var path = $"{Categories}/{source.Id}";
        var item = await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, source.Id));
        var second = await CreateAsync<TransactionResponse>(client, Transactions, Entry(hidden.Id, source.Id));
        var deleted = await CreateAsync<TransactionResponse>(client, Transactions, Entry(cash.Id, source.Id));
        (await client.DeleteAsync($"{Transactions}/{deleted.Id}")).EnsureSuccessStatusCode();
        (await client.DeleteAsync($"{Wallets}/{hidden.Id}")).EnsureSuccessStatusCode();
        var impact = (await client.GetFromJsonAsync<CategoryImpact>(path + "/impact"))!;
        Assert.Equal(2, impact.TransactionCount);
        Assert.Contains(hidden.Id, impact.WalletIds);
        Assert.Contains(cash.Id, impact.WalletIds);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync($"{Categories}/{other.Id}/merge",
            new { destinationId = source.Id })).StatusCode);
        foreach (var destinationId in new[] { source.Id, income.Id, limited.Id })
            await AssertFieldErrorAsync(await client.PostAsJsonAsync(path + "/merge", new { destinationId }), "destinationId");
        Assert.Equal(HttpStatusCode.Conflict, (await client.DeleteAsync(path)).StatusCode);
        Assert.Equal(item, await client.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{item.Id}"));
        (await client.PostAsJsonAsync(path + "/merge", new { destinationId = other.Id })).EnsureSuccessStatusCode();
        Assert.Equal(source, await client.GetFromJsonAsync<CategoryResponse>(path));
        Assert.Equal(item with { CategoryId = other.Id }, await client.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{item.Id}"));
        Assert.Equal(-500, (await GetWalletAsync(client, cash.Id)).BalanceMinor);
        await using var db = api.OpenDatabase();
        Assert.Equal(other.Id, (await db.Transactions.IgnoreQueryFilters().SingleAsync(t => t.Id == second.Id)).CategoryId);
        Assert.Equal(source.Id, (await db.Transactions.IgnoreQueryFilters().SingleAsync(t => t.Id == deleted.Id)).CategoryId);
        (await client.DeleteAsync(path)).EnsureSuccessStatusCode();
    }
}
