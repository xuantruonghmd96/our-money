using System.Net;
using System.Net.Http.Json;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    [Fact]
    public async Task SystemPreferencesAndMergesOnlyAffectTheCurrentAccount()
    {
        using var alice = await SignInAsync();
        using var bob = await SignInAsync();
        var cash = await CreateWalletAsync(alice);
        var bank = await CreateWalletAsync(alice, name: "Bank");
        var foreign = await CreateWalletAsync(bob);
        var category = await SystemCategoryAsync(alice, "expense.lost");
        var other = await SystemCategoryAsync(alice, "expense.other");
        var path = $"{Categories}/{category.Id}";
        var a = await CreateAsync<TransactionResponse>(alice, Transactions, Entry(bank.Id, category.Id));
        var b = await CreateAsync<TransactionResponse>(bob, Transactions, Entry(foreign.Id, category.Id));
        await AssertFieldErrorAsync(await alice.PutAsJsonAsync(path, new { walletIds = new[] { foreign.Id } }), "walletIds");
        foreach (var edit in new object[] { new { icon = "basic.wallet" }, new { parentId = other.Id }, new { name = "Bad" } })
            Assert.Equal(HttpStatusCode.Forbidden, (await alice.PutAsJsonAsync(path, edit)).StatusCode);

        var selected = await alice.PutAsJsonAsync(path, new { walletIds = new[] { cash.Id } });
        Assert.Equal(cash.Id, Assert.Single((await selected.Content.ReadFromJsonAsync<CategoryResponse>())!.WalletIds!));
        Assert.Equal(HttpStatusCode.NotFound, (await alice.PostAsJsonAsync(Transactions, Entry(bank.Id, category.Id))).StatusCode);
        var allowed = await CreateAsync<TransactionResponse>(alice, Transactions, Entry(cash.Id, category.Id));
        (await alice.PutAsJsonAsync(path, new { hiddenFromCreation = true })).EnsureSuccessStatusCode();
        var hidden = await SystemCategoryAsync(alice, "expense.lost");
        Assert.True(hidden.HiddenFromCreation);
        Assert.Equal(cash.Id, Assert.Single(hidden.WalletIds!));
        Assert.Equal(HttpStatusCode.NotFound, (await alice.PostAsJsonAsync(Transactions, Entry(cash.Id, category.Id))).StatusCode);
        (await alice.PutAsJsonAsync($"{Transactions}/{a.Id}", Entry(bank.Id, category.Id, 700))).EnsureSuccessStatusCode();
        Assert.Equal(2, (await alice.GetFromJsonAsync<CategoryImpact>(path + "/impact"))!.TransactionCount);
        Assert.Equal(category, await SystemCategoryAsync(bob, "expense.lost"));
        (await bob.PostAsJsonAsync(Transactions, Entry(foreign.Id, category.Id))).EnsureSuccessStatusCode();

        var destination = $"{Categories}/{other.Id}";
        (await alice.PutAsJsonAsync(destination, new { walletIds = new[] { cash.Id } })).EnsureSuccessStatusCode();
        var merge = new { destinationId = other.Id };
        await AssertFieldErrorAsync(await alice.PostAsJsonAsync(path + "/merge", merge), "destinationId");
        (await alice.PutAsJsonAsync(destination, new { walletIds = (Guid[]?)null })).EnsureSuccessStatusCode();
        (await alice.PostAsJsonAsync(path + "/merge", merge)).EnsureSuccessStatusCode();
        foreach (var id in new[] { allowed.Id, a.Id })
            Assert.Equal(other.Id, (await alice.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{id}"))!.CategoryId);
        Assert.Equal(b, await bob.GetFromJsonAsync<TransactionResponse>($"{Transactions}/{b.Id}"));
        Assert.True((await SystemCategoryAsync(alice, "expense.lost")).HiddenFromCreation);
        (await alice.PutAsJsonAsync(path, new { walletIds = (Guid[]?)null, hiddenFromCreation = false })).EnsureSuccessStatusCode();
        Assert.Equal(category, await SystemCategoryAsync(alice, "expense.lost"));
        (await alice.PostAsJsonAsync(Transactions, Entry(bank.Id, category.Id))).EnsureSuccessStatusCode();
    }

    [Fact]
    public async Task HiddenCategoriesPreserveReportsAndOpeningBalances()
    {
        using var client = await SignInAsync();
        var cash = await CreateWalletAsync(client);
        var other = await SystemCategoryAsync(client, "income.other");
        (await client.PutAsJsonAsync($"{Categories}/{other.Id}",
            new { hiddenFromCreation = true, walletIds = new[] { cash.Id } })).EnsureSuccessStatusCode();
        var wallet = await CreateAsync<WalletResponse>(client, Wallets,
            new { name = "Savings", currency = "VND", openingBalanceMinor = 321, localDate = "2026-12-01" });
        Assert.Equal(321, wallet.BalanceMinor);
        var opening = Assert.Single((await client.GetFromJsonAsync<TransactionResponse[]>($"{Transactions}?walletId={wallet.Id}"))!);
        Assert.Equal(other.Id, opening.CategoryId);
        Assert.False(opening.IncludeInReports);

        var custom = await CreateAsync<CategoryResponse>(client, Categories,
            new { name = "Gift", type = "expense", hiddenFromCreation = true });
        Assert.True(custom.HiddenFromCreation);
        var path = $"{Categories}/{custom.Id}";
        (await client.PutAsJsonAsync(path, new { name = "Gift", hiddenFromCreation = false })).EnsureSuccessStatusCode();
        var entry = Entry(cash.Id, custom.Id);
        await CreateAsync<TransactionResponse>(client, Transactions, entry);
        (await client.PutAsJsonAsync(path, new { name = "Gift", hiddenFromCreation = true })).EnsureSuccessStatusCode();
        Assert.Equal(HttpStatusCode.NotFound, (await client.PostAsJsonAsync(Transactions, entry)).StatusCode);
        var report = await client.GetFromJsonAsync<ReportResponse>($"{Monthly}&currency=VND");
        Assert.Equal(custom.Id, Assert.Single(report!.Categories).CategoryId);
        Assert.Equal(500, report.OutflowMinor);
    }

    [Fact]
    public async Task DebtSupportsPersonalSettingsButRejectsMergesAndDeletion()
    {
        using var client = await SignInAsync();
        var wallet = await CreateWalletAsync(client);
        var catalog = (await client.GetFromJsonAsync<CategoryResponse[]>(Categories + "?includeDebt=true"))!;
        var lend = catalog.Single(c => c.SystemKey == "debt.lend");
        var borrow = catalog.Single(c => c.SystemKey == "debt.borrow");
        var path = $"{Categories}/{lend.Id}";
        var edit = await client.PutAsJsonAsync(path, new { walletIds = new[] { wallet.Id }, hiddenFromCreation = true });
        var saved = (await edit.Content.ReadFromJsonAsync<CategoryResponse>())!;
        Assert.True(saved.HiddenFromCreation);
        Assert.Equal(wallet.Id, Assert.Single(saved.WalletIds!));
        Assert.Equal(HttpStatusCode.Forbidden, (await client.PostAsJsonAsync(path + "/merge", new { destinationId = borrow.Id })).StatusCode);
        Assert.Equal(HttpStatusCode.Forbidden, (await client.DeleteAsync(path)).StatusCode);
        await using var db = api.OpenDatabase();
        var definition = await db.Categories.IgnoreQueryFilters(["Owner"]).SingleAsync(c => c.Id == lend.Id);
        Assert.True(definition.AppliesToAllWallets);
        Assert.Null(definition.OwnerId);
    }
}
