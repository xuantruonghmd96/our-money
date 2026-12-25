using System.IO.Compression;
using System.Data.Common;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using Xunit;

namespace OurMoney.Api.Tests;

public partial class CoreApiTests
{
    private const string SyncPush = "/api/v1/sync/push";
    private const string SyncPull = "/api/v1/sync/pull";
    private const string AppVersionHeader = "X-App-Version";
    private const string IdempotencyHeader = "Idempotency-Key";

    [Fact]
    public async Task SyncRequiresAuthenticationAndChecksTheMinimumBuild()
    {
        using var anonymous = api.Factory.CreateClient();
        Assert.Equal(HttpStatusCode.Unauthorized, (await anonymous.GetAsync(SyncPull)).StatusCode);
        Assert.Equal(HttpStatusCode.Unauthorized,
            (await anonymous.PostAsJsonAsync(SyncPush, new { changes = new object[0] })).StatusCode);

        using var client = await SignInAsync();
        Assert.Equal(HttpStatusCode.BadRequest, (await client.GetAsync(SyncPull)).StatusCode);
        using var request = new HttpRequestMessage(HttpMethod.Get, SyncPull);
        request.Headers.Add(AppVersionHeader, "0.1.0");
        using var malformed = await client.SendAsync(request);
        Assert.Equal(HttpStatusCode.BadRequest, malformed.StatusCode);
        Assert.Equal("invalid_app_version", (await malformed.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString());

        using var upgraded = api.Factory.WithWebHostBuilder(builder => builder.UseSetting("Sync:MinimumAppVersion", "2"));
        using var outdated = await SignInAsync(factory: upgraded);
        outdated.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        using var response = await outdated.GetAsync(SyncPull);
        Assert.Equal(HttpStatusCode.Forbidden, response.StatusCode);
        var error = await response.Content.ReadFromJsonAsync<JsonElement>();
        Assert.Equal("app_update_required", error.GetProperty("code").GetString());
        Assert.Equal(2, error.GetProperty("minimumAppVersion").GetInt32());
    }

    [Fact]
    public async Task SyncOrdersDependenciesAndReportsFailuresInRequestOrder()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        var parent = Guid.CreateVersion7();
        var child = Guid.CreateVersion7();
        var invalid = Guid.CreateVersion7();
        var transaction = Guid.CreateVersion7();
        var rejected = Guid.CreateVersion7();
        var changes = await PushAsync(client,
            Change("transaction", transaction, TransactionData(wallet, child)),
            Change("transaction", rejected, TransactionData(invalid, child)),
            Change("category", child, CategoryData("Child", parent)),
            Change("wallet", invalid, WalletData("Invalid", type: "other")),
            Change("category", parent, CategoryData("Parent")),
            Change("wallet", wallet, WalletData("Offline wallet")));

        Assert.Equal(new[] { "accepted", "rejected", "accepted", "rejected", "accepted", "accepted" },
            changes.Select(Status));
        Assert.Equal("dependency_rejected", changes[1].GetProperty("reason").GetString());
        Assert.Equal(invalid, changes[1].GetProperty("walletId").GetGuid());
        Assert.Equal(9_007_199_254_740_999, changes[1].GetProperty("amountMinor").GetInt64());
        Assert.Equal(child, (await PullRowAsync(client, transaction)).GetProperty("data").GetProperty("categoryId").GetGuid());
    }

    [Fact]
    public async Task PullCompressesTheSnapshotAndRetainsHistoryInDeletedWallets()
    {
        using var client = await SyncClientAsync();
        using var other = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        var transaction = Guid.CreateVersion7();
        var category = await SystemCategoryAsync(client, "expense.other");
        var otherWallet = Guid.CreateVersion7();
        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(other, Change("wallet", otherWallet, WalletData("Other"))))));
        await PushAsync(client, Change("wallet", wallet, WalletData("History")),
            Change("transaction", transaction, TransactionData(wallet, category.Id)));
        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client,
            Change("wallet", wallet, WalletData("Ignore replacement"), deleted: true, time: Past.AddSeconds(1))))));

        using var request = new HttpRequestMessage(HttpMethod.Get, SyncPull);
        request.Headers.AcceptEncoding.ParseAdd("gzip");
        using var response = await client.SendAsync(request);
        response.EnsureSuccessStatusCode();
        Assert.Contains("gzip", response.Content.Headers.ContentEncoding);
        using var gzip = new GZipStream(await response.Content.ReadAsStreamAsync(), CompressionMode.Decompress);
        using var body = await JsonDocument.ParseAsync(gzip);
        var rows = body.RootElement.GetProperty("rows").EnumerateArray().ToArray();
        JsonElement Row(Guid id) => Assert.Single(rows, row => row.GetProperty("id").GetGuid() == id);
        Assert.True(Row(wallet).GetProperty("isDeleted").GetBoolean());
        Assert.Equal("History", Row(wallet).GetProperty("data").GetProperty("name").GetString());
        Assert.False(Row(transaction).GetProperty("isDeleted").GetBoolean());
        Assert.Equal(JsonValueKind.Null, Row(category.Id).GetProperty("ownerId").ValueKind);
        Assert.DoesNotContain(rows, row => row.GetProperty("id").GetGuid() == otherWallet);
        Assert.DoesNotContain("securityStamp", body.RootElement.GetRawText(), StringComparison.OrdinalIgnoreCase);
        Assert.Equal(rows.Max(row => row.GetProperty("updatedAt").GetDateTimeOffset()),
            body.RootElement.GetProperty("cursor").GetDateTimeOffset());
    }

    [Fact]
    public async Task SyncPreservesTransactionsMadeBeforeOfflineReferenceDeletions()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        var entry = Guid.CreateVersion7();
        var eventId = Guid.CreateVersion7();
        var participantId = Guid.CreateVersion7();
        var category = (await SystemCategoryAsync(client, "expense.other")).Id;
        var data = TransactionData(wallet, category, eventId: eventId, participantId: participantId);
        var batch = await PushAsync(client,
            Change("transaction", entry, data),
            Change("wallet", wallet, WalletData("Removed offline"), deleted: true, time: Past.AddSeconds(1)),
            Change("event", eventId, new { name = "Trip", icon = "basic.wallet" }, deleted: true, time: Past.AddSeconds(1)),
            Change("participant", participantId, new { name = "Passenger" }, deleted: true, time: Past.AddSeconds(1)),
            Change("transaction", Guid.CreateVersion7(), data, time: Past.AddSeconds(2)));
        Assert.Equal(new[] { "accepted", "accepted", "accepted", "accepted", "rejected" }, batch.Select(Status));
        var history = await PullRowAsync(client, entry);
        Assert.False(history.GetProperty("isDeleted").GetBoolean());
        Assert.Equal(eventId, history.GetProperty("data").GetProperty("eventId").GetGuid());
        Assert.Equal(participantId, history.GetProperty("data").GetProperty("participantId").GetGuid());
        Assert.True((await PullRowAsync(client, wallet)).GetProperty("isDeleted").GetBoolean());
    }

    [Fact]
    public async Task SyncKeepsTheExistingRowOnTiesAndClampsFutureTimestamps()
    {
        using var client = await SyncClientAsync();
        var id = Guid.CreateVersion7();
        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client, Change("wallet", id, WalletData("First"))))));
        Assert.Equal("unchanged", Status(Assert.Single(await PushAsync(client, Change("wallet", id, WalletData("Tie"))))));
        Assert.Equal("First", (await PullRowAsync(client, id)).GetProperty("data").GetProperty("name").GetString());
        var ahead = api.Clock.Now.AddYears(1);
        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client, Change("wallet", id, WalletData("Clamped"), time: ahead)))));
        var row = await PullRowAsync(client, id);
        Assert.InRange(row.GetProperty("clientUpdatedAt").GetDateTimeOffset(), api.Clock.Now.AddTicks(-9), api.Clock.Now);
        Assert.Equal("Clamped", row.GetProperty("data").GetProperty("name").GetString());
    }

    [Fact]
    public async Task PullOverlapIsInclusiveAndAnEmptyPullRetainsTheCursor()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        await PushAsync(client, Change("wallet", wallet, WalletData("Boundary")));
        var updated = (await PullRowAsync(client, wallet)).GetProperty("updatedAt").GetDateTimeOffset();
        var boundary = updated.AddSeconds(5);
        Assert.Contains((await PullSinceAsync(client, boundary)).GetProperty("rows").EnumerateArray(),
            row => row.GetProperty("id").GetGuid() == wallet);

        var afterBoundary = boundary.AddTicks(TimeSpan.TicksPerMicrosecond);
        var empty = await PullSinceAsync(client, afterBoundary);
        Assert.Empty(empty.GetProperty("rows").EnumerateArray());
        Assert.Equal(afterBoundary, empty.GetProperty("cursor").GetDateTimeOffset());
    }

    [Fact]
    public async Task PullDoesNotAdvancePastAnUncommittedWrite()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        await PushAsync(client, Change("wallet", wallet, WalletData("Before")));
        var first = await client.GetFromJsonAsync<JsonElement>(SyncPull);
        var cursor = first.GetProperty("cursor").GetDateTimeOffset();

        await using var db = api.OpenDatabase();
        await using var writer = await db.Database.BeginTransactionAsync();
        await db.Database.ExecuteSqlInterpolatedAsync($"UPDATE wallets SET name = 'Late commit' WHERE id = {wallet}");
        using var blocked = await client.GetAsync(SyncPull + "?cursor=" + Uri.EscapeDataString(cursor.ToString("O")));
        Assert.Equal(HttpStatusCode.Conflict, blocked.StatusCode);
        Assert.Equal("sync_pull_busy", (await blocked.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString());
        await writer.CommitAsync();

        var after = await PullSinceAsync(client, cursor);
        var row = Assert.Single(after.GetProperty("rows").EnumerateArray(), item => item.GetProperty("id").GetGuid() == wallet);
        Assert.Equal("Late commit", row.GetProperty("data").GetProperty("name").GetString());
    }

    [Fact]
    public async Task SyncDoesNotChangeSharedCategoriesOrAnotherAccountsRecords()
    {
        using var client = await SyncClientAsync();
        using var other = await SyncClientAsync();
        var category = await SystemCategoryAsync(client, "expense.other");
        var wallet = Guid.CreateVersion7();
        await PushAsync(other, Change("wallet", wallet, WalletData("Other account")));

        var attempts = await PushAsync(client,
            Change("category", category.Id, CategoryData("Replace shared category"), deleted: true),
            Change("wallet", wallet, WalletData("Replace private wallet"), time: Past.AddHours(1)),
            Change("transaction", Guid.CreateVersion7(), TransactionData(wallet, category.Id)));
        Assert.All(attempts, result => Assert.Equal("rejected", Status(result)));
        Assert.Equal("category_locked", attempts[0].GetProperty("reason").GetString());
        Assert.Equal("Other account", (await PullRowAsync(other, wallet)).GetProperty("data").GetProperty("name").GetString());

        var preferences = Assert.Single((await client.GetFromJsonAsync<JsonElement>(SyncPull)).GetProperty("rows").EnumerateArray(),
            row => row.GetProperty("entity").GetString() == "preferences");
        var preferenceId = preferences.GetProperty("id").GetGuid();
        var settings = new { baseCurrency = "USD", weekStartsOn = 0, language = "vi" };
        Assert.Equal("rejected", Status(Assert.Single(await PushAsync(other, Change("preferences", preferenceId, settings)))));
        var clockBefore = api.Clock.Now;
        try
        {
            api.Clock.Now = clockBefore.AddSeconds(2);
            Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client,
                Change("preferences", preferenceId, settings, time: clockBefore.AddSeconds(1))))));
        }
        finally
        {
            api.Clock.Now = clockBefore;
        }
        Assert.Equal("vi", (await PullRowAsync(client, preferenceId)).GetProperty("data").GetProperty("language").GetString());
    }

    [Fact]
    public async Task SyncCreatesTransfersAtomicallyAndKeepsTheFeeUntilTheLastSideIsDeleted()
    {
        using var client = await SyncClientAsync();
        var sourceWallet = Guid.CreateVersion7();
        var destinationWallet = Guid.CreateVersion7();
        var source = Guid.CreateVersion7();
        var destination = Guid.CreateVersion7();
        var fee = Guid.CreateVersion7();
        var sent = (await SystemCategoryAsync(client, "expense.sent_money")).Id;
        var received = (await SystemCategoryAsync(client, "income.received_money")).Id;
        var other = (await SystemCategoryAsync(client, "expense.other")).Id;
        await PushAsync(client, Change("wallet", sourceWallet, WalletData("Cash")),
            Change("wallet", destinationWallet, WalletData("Bank", currency: "USD")));

        var send = TransactionData(sourceWallet, sent, destination, fee, 700_000);
        var receive = TransactionData(destinationWallet, received, amountMinor: 2750);
        var invalid = await PushAsync(client, Change("transaction", destination, receive),
            Change("transaction", fee, TransactionData(destinationWallet, other, amountMinor: 500)),
            Change("transaction", source, send));
        Assert.All(invalid, result => Assert.Equal("rejected", Status(result)));
        Assert.DoesNotContain((await client.GetFromJsonAsync<JsonElement>(SyncPull)).GetProperty("rows").EnumerateArray(),
            row => row.GetProperty("entity").GetString() == "transaction");

        var payFee = TransactionData(sourceWallet, other, amountMinor: 500);
        var valid = await PushAsync(client, Change("transaction", destination, receive), Change("transaction", fee, payFee),
            Change("transaction", source, send));
        Assert.All(valid, result => Assert.Equal("accepted", Status(result)));
        var sentData = (await PullRowAsync(client, source)).GetProperty("data");
        Assert.Equal("0.0000392857142857", sentData.GetProperty("transferRate").GetString());
        Assert.False(sentData.GetProperty("includeInReports").GetBoolean());
        Assert.True((await PullRowAsync(client, fee)).GetProperty("data").GetProperty("includeInReports").GetBoolean());

        var newerDestination = TransactionData(destinationWallet, received, amountMinor: 2800);
        await PushAsync(client, Change("transaction", destination, newerDestination, time: Past.AddSeconds(2)));
        var conflictedPair = await PushAsync(client,
            Change("transaction", source, TransactionData(sourceWallet, sent, destination, fee, 710_000), time: Past.AddSeconds(1)),
            Change("transaction", destination, receive, time: Past.AddSeconds(1)));
        Assert.Equal(new[] { "accepted", "unchanged" }, conflictedPair.Select(Status));
        Assert.Equal(710_000, (await PullRowAsync(client, source)).GetProperty("data").GetProperty("amountMinor").GetInt64());
        Assert.Equal(2800, (await PullRowAsync(client, destination)).GetProperty("data").GetProperty("amountMinor").GetInt64());

        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client,
            Change("transaction", source, send, deleted: true, time: Past.AddSeconds(3))))));
        Assert.False((await PullRowAsync(client, fee)).GetProperty("isDeleted").GetBoolean());
        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client,
            Change("transaction", destination, receive, deleted: true, time: Past.AddSeconds(4))))));
        Assert.True((await PullRowAsync(client, fee)).GetProperty("isDeleted").GetBoolean());
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task SyncMergesTransferHistoryWithoutChangingItsLinksOrFlag(bool createOffline)
    {
        using var client = await SyncClientAsync();
        var from = Guid.CreateVersion7();
        var to = Guid.CreateVersion7();
        var sent = (await SystemCategoryAsync(client, "expense.sent_money")).Id;
        var received = (await SystemCategoryAsync(client, "income.received_money")).Id;
        var target = Guid.CreateVersion7();
        var source = Guid.CreateVersion7();
        var destination = Guid.CreateVersion7();
        await PushAsync(client, Change("wallet", from, WalletData("Cash")),
            Change("wallet", to, WalletData("Bank")), Change("category", target, CategoryData("Movement")));
        var receive = Change("transaction", destination, TransactionData(to, received, amountMinor: 100));
        if (!createOffline)
        {
            await PushAsync(client, receive,
                Change("transaction", source, TransactionData(from, sent, destination, amountMinor: 100)));
        }

        var merged = new
        {
            walletId = from,
            categoryId = target,
            categoryMergeFromId = sent,
            transferDestinationId = destination,
            amountMinor = 100,
            occurredAt = Past.UtcDateTime,
            localDate = "2026-01-02",
            includeInReports = false,
            reportFlagOverridden = false
        };
        var push = Change("transaction", source, merged, time: Past.AddSeconds(1));
        var results = createOffline ? await PushAsync(client, push, receive) : await PushAsync(client, push);
        Assert.All(results, result => Assert.Equal("accepted", Status(result)));
        var row = (await PullRowAsync(client, source)).GetProperty("data");
        Assert.Equal(target, row.GetProperty("categoryId").GetGuid());
        Assert.Equal(destination, row.GetProperty("transferDestinationId").GetGuid());
        Assert.False(row.GetProperty("includeInReports").GetBoolean());
        Assert.False(row.GetProperty("reportFlagOverridden").GetBoolean());
        Assert.False((await PullRowAsync(client, sent)).GetProperty("isDeleted").GetBoolean());

        var lastTarget = Guid.CreateVersion7();
        await PushAsync(client, Change("category", lastTarget, CategoryData("Wallet movements")));
        // A device can queue another merge before the result of the first reaches its local snapshot.
        var followUp = new
        {
            merged.walletId,
            categoryId = lastTarget,
            merged.categoryMergeFromId,
            merged.transferDestinationId,
            merged.amountMinor,
            merged.occurredAt,
            merged.localDate,
            merged.includeInReports,
            merged.reportFlagOverridden
        };
        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client,
            Change("transaction", source, followUp, time: Past.AddSeconds(2))))));
        Assert.Equal(lastTarget, (await PullRowAsync(client, source)).GetProperty("data").GetProperty("categoryId").GetGuid());
    }

    [Fact]
    public async Task SyncEditsAnAutomaticEntryAfterItsFirstPushWasCommitted()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        var id = Guid.CreateVersion7();
        var category = (await SystemCategoryAsync(client, "income.other")).Id;
        object Entry(long amountMinor) => new
        {
            walletId = wallet,
            categoryId = category,
            amountMinor,
            occurredAt = Past.UtcDateTime,
            localDate = "2026-01-02",
            includeInReports = false,
            reportFlagOverridden = false,
            origin = "openingBalance"
        };
        await PushAsync(client, Change("wallet", wallet, WalletData("Cash")),
            Change("transaction", id, Entry(100)));

        Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client,
            Change("transaction", id, Entry(200), time: Past.AddSeconds(1))))));
        var updated = (await PullRowAsync(client, id)).GetProperty("data");
        Assert.Equal(200, updated.GetProperty("amountMinor").GetInt64());
        Assert.False(updated.GetProperty("includeInReports").GetBoolean());
    }

    [Theory]
    [InlineData(true, true)]
    [InlineData(false, true)]
    [InlineData(false, false)]
    public async Task SyncReappliesReportDefaultWhenTheSurvivingTransferSideChangesCategory(bool firstPush, bool samePush)
    {
        using var client = await SyncClientAsync();
        var from = Guid.CreateVersion7();
        var to = Guid.CreateVersion7();
        var source = Guid.CreateVersion7();
        var destination = Guid.CreateVersion7();
        var sent = (await SystemCategoryAsync(client, "expense.sent_money")).Id;
        var received = (await SystemCategoryAsync(client, "income.received_money")).Id;
        var other = (await SystemCategoryAsync(client, "expense.other")).Id;
        await PushAsync(client, Change("wallet", from, WalletData("Cash")),
            Change("wallet", to, WalletData("Bank")));
        if (!firstPush)
        {
            await PushAsync(client,
                Change("transaction", source, TransactionData(from, sent, destination, amountMinor: 100)),
                Change("transaction", destination, TransactionData(to, received, amountMinor: 100)));
        }
        var deleted = Change("transaction", destination, TransactionData(to, received, amountMinor: 100),
            deleted: true, time: Past.AddSeconds(1));
        var changed = Change("transaction", source, TransactionData(from, other, destination, amountMinor: 100),
            time: Past.AddSeconds(2));
        if (samePush)
        {
            Assert.All(await PushAsync(client, changed, deleted), result => Assert.Equal("accepted", Status(result)));
        }
        else
        {
            await PushAsync(client, deleted);
            Assert.Equal("accepted", Status(Assert.Single(await PushAsync(client, changed))));
        }
        var updated = (await PullRowAsync(client, source)).GetProperty("data");
        Assert.True(updated.GetProperty("includeInReports").GetBoolean());
        Assert.False(updated.GetProperty("reportFlagOverridden").GetBoolean());
    }

    [Fact]
    public void TransferRatesUseTheSameRsdMinorUnitsAsTheClients()
    {
        Assert.Equal(0.5m, OurMoney.Api.Core.TransferRate.Calculate("RSD", 200, "USD", 100));
    }

    [Fact]
    public async Task APageOfALargeMergeCommitsBeforeAnInterruptedLaterPage()
    {
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        client.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        var wallet = Guid.CreateVersion7();
        var source = (await SystemCategoryAsync(client, "expense.withdraw")).Id;
        var target = (await SystemCategoryAsync(client, "expense.other")).Id;
        var ids = Enumerable.Range(0, 16).Select(_ => Guid.CreateVersion7()).ToArray();
        await PushAsync(client, new[] { Change("wallet", wallet, WalletData("Cash")) }
            .Concat(ids.Select(id => Change("transaction", id, TransactionData(wallet, source, amountMinor: 100)))).ToArray());

        var moves = ids.Select((id, index) => Change("transaction", id, new
        {
            walletId = wallet,
            categoryId = target,
            categoryMergeFromId = source,
            amountMinor = 100,
            occurredAt = Past.UtcDateTime,
            localDate = "2026-01-02",
            includeInReports = true,
            reportFlagOverridden = false,
            note = index == 14 ? "interrupt later page" : null
        }, time: Past.AddSeconds(1))).ToArray();
        using var failing = api.Factory.WithWebHostBuilder(builder => builder.ConfigureServices(services =>
            services.AddDbContext<Data.MoneyDbContext>(options => options.AddInterceptors(new FailMergeWrite()))));
        using var interrupted = await SignInAsync(email, login: true, factory: failing);
        interrupted.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        var key = Guid.CreateVersion7();
        await Assert.ThrowsAsync<DbUpdateException>(() => PushWithKeyAsync(interrupted, key, moves));
        Assert.Equal(target, (await PullRowAsync(client, ids[0])).GetProperty("data").GetProperty("categoryId").GetGuid());
        Assert.Equal(source, (await PullRowAsync(client, ids[14])).GetProperty("data").GetProperty("categoryId").GetGuid());
        Assert.All(await PushWithKeyAsync(client, key, moves), result => Assert.Equal("accepted", Status(result)));
    }

    private sealed class FailMergeWrite : DbCommandInterceptor
    {
        public override ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(DbCommand command,
            CommandEventData eventData, InterceptionResult<DbDataReader> result, CancellationToken cancellationToken = default)
        {
            if (command.CommandText.Contains("UPDATE transactions", StringComparison.Ordinal)
                && command.Parameters.Cast<DbParameter>().Any(parameter => Equals(parameter.Value, "interrupt later page")))
                throw new InvalidOperationException("Simulated interruption during a category merge.");
            return base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
        }
    }

    [Fact]
    public async Task FirstPushKeepsAmountsEditedOnOnlyOneSideOfASameCurrencyTransfer()
    {
        using var client = await SyncClientAsync();
        var from = Guid.CreateVersion7();
        var to = Guid.CreateVersion7();
        var source = Guid.CreateVersion7();
        var destination = Guid.CreateVersion7();
        var sent = (await SystemCategoryAsync(client, "expense.sent_money")).Id;
        var received = (await SystemCategoryAsync(client, "income.received_money")).Id;
        var results = await PushAsync(client,
            Change("wallet", from, WalletData("Cash")),
            Change("wallet", to, WalletData("Bank")),
            Change("transaction", source, TransactionData(from, sent, destination, amountMinor: 200)),
            Change("transaction", destination, TransactionData(to, received, amountMinor: 150)));
        Assert.All(results, result => Assert.Equal("accepted", Status(result)));
        Assert.Equal("0.7500000000000000", (await PullRowAsync(client, source))
            .GetProperty("data").GetProperty("transferRate").GetString());
    }

    [Fact]
    public async Task FirstPushKeepsAnEntryMergedOutOfAnOfflineDeletedCategory()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        var from = Guid.CreateVersion7();
        var transaction = Guid.CreateVersion7();
        var target = (await SystemCategoryAsync(client, "expense.other")).Id;
        var change = new
        {
            walletId = wallet,
            categoryId = target,
            categoryMergeFromId = from,
            amountMinor = 100,
            occurredAt = Past.UtcDateTime,
            localDate = "2026-01-02",
            includeInReports = true,
            reportFlagOverridden = false
        };
        var results = await PushAsync(client,
            Change("wallet", wallet, WalletData("Cash")),
            Change("transaction", transaction, change, time: Past.AddSeconds(1)),
            Change("category", from, CategoryData("Offline category"), deleted: true, time: Past.AddSeconds(2)));
        Assert.All(results, result => Assert.Equal("accepted", Status(result)));
        Assert.Equal(target, (await PullRowAsync(client, transaction)).GetProperty("data").GetProperty("categoryId").GetGuid());
        Assert.True((await PullRowAsync(client, from)).GetProperty("isDeleted").GetBoolean());
    }

    [Theory]
    [InlineData("source")]
    [InlineData("destination")]
    [InlineData("fee")]
    public async Task FirstPushKeepsTransferHistoryWhenASideOrFeeWasDeletedOffline(string deleted)
    {
        using var client = await SyncClientAsync();
        var from = Guid.CreateVersion7();
        var to = Guid.CreateVersion7();
        var source = Guid.CreateVersion7();
        var destination = Guid.CreateVersion7();
        var fee = Guid.CreateVersion7();
        var sentCategory = (await SystemCategoryAsync(client, "expense.sent_money")).Id;
        var receivedCategory = (await SystemCategoryAsync(client, "income.received_money")).Id;
        var otherCategory = (await SystemCategoryAsync(client, "expense.other")).Id;
        var results = await PushAsync(client,
            Change("transaction", source, TransactionData(from, sentCategory, destination, fee, 700_000), deleted == "source"),
            Change("transaction", destination, TransactionData(to, receivedCategory, amountMinor: 2750), deleted == "destination"),
            Change("transaction", fee, TransactionData(from, otherCategory, amountMinor: 500), deleted == "fee"),
            Change("wallet", to, WalletData("Bank", currency: "USD"), deleted == "destination", Past.AddSeconds(1)),
            Change("wallet", from, WalletData("Cash")));

        Assert.All(results, result => Assert.Equal("accepted", Status(result)));
        var sendingRow = await PullRowAsync(client, source);
        var sent = sendingRow.GetProperty("data");
        Assert.Equal(deleted == "source", sendingRow.GetProperty("isDeleted").GetBoolean());
        Assert.Equal(deleted == "destination", (await PullRowAsync(client, destination)).GetProperty("isDeleted").GetBoolean());
        Assert.Equal(deleted == "fee", (await PullRowAsync(client, fee)).GetProperty("isDeleted").GetBoolean());
        Assert.Equal(destination, sent.GetProperty("transferDestinationId").GetGuid());
        Assert.Equal(fee, sent.GetProperty("transferFeeId").GetGuid());
        Assert.Equal(700_000, sent.GetProperty("amountMinor").GetInt64());
        Assert.Equal("0.0000392857142857", sent.GetProperty("transferRate").GetString());
    }

    [Fact]
    public async Task NewerWalletSnapshotCannotRestoreADeletedWalletOrRevealItsTransactions()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        var entry = Guid.CreateVersion7();
        var category = (await SystemCategoryAsync(client, "expense.other")).Id;
        await PushAsync(client, Change("wallet", wallet, WalletData("Before")),
            Change("transaction", entry, TransactionData(wallet, category)));
        await PushAsync(client, Change("wallet", wallet, WalletData("Before"), deleted: true, time: Past.AddSeconds(1)));

        var update = await PushAsync(client, Change("wallet", wallet, WalletData("Renamed offline"), time: Past.AddSeconds(2)));
        Assert.Equal("accepted", Status(Assert.Single(update)));
        var tombstone = await PullRowAsync(client, wallet);
        Assert.True(tombstone.GetProperty("isDeleted").GetBoolean());
        Assert.Equal("Renamed offline", tombstone.GetProperty("data").GetProperty("name").GetString());
        Assert.False((await PullRowAsync(client, entry)).GetProperty("isDeleted").GetBoolean());
        Assert.Equal(HttpStatusCode.NotFound, (await client.GetAsync($"/api/v1/transactions/{entry}")).StatusCode);
    }

    [Fact]
    public async Task SyncUsesCategoryWalletRulesAndPromotesChildrenOnDeletion()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        var wrongWallet = Guid.CreateVersion7();
        var parent = Guid.CreateVersion7();
        var child = Guid.CreateVersion7();
        var assignment = Guid.CreateVersion7();
        var entry = Guid.CreateVersion7();
        var restricted = new { name = "Assigned", type = "expense", appliesToAllWallets = false };
        var bare = await PushAsync(client, Change("category", parent, restricted));
        Assert.Equal("invalid_wallet_scope", Assert.Single(bare).GetProperty("reason").GetString());

        var batch = await PushAsync(client,
            Change("transaction", entry, TransactionData(wallet, parent)),
            Change("categoryWallet", assignment, new { categoryId = parent, walletId = wallet }),
            Change("category", parent, restricted),
            Change("wallet", wallet, WalletData("Assigned")),
            Change("wallet", wrongWallet, WalletData("Unassigned")),
            Change("category", child, CategoryData("Child", parent)),
            Change("transaction", Guid.CreateVersion7(), TransactionData(wrongWallet, parent)));
        Assert.All(batch[..^1], result => Assert.Equal("accepted", Status(result)));
        Assert.Equal("reference_unavailable", batch[^1].GetProperty("reason").GetString());

        var tombstone = Change("category", parent, restricted, deleted: true, time: Past.AddSeconds(1));
        Assert.Equal("category_in_use", Assert.Single(await PushAsync(client, tombstone)).GetProperty("reason").GetString());
        Assert.All(await PushAsync(client, tombstone,
            Change("transaction", entry, TransactionData(wallet, parent), deleted: true, time: Past.AddSeconds(1))),
            result => Assert.Equal("accepted", Status(result)));
        Assert.True((await PullRowAsync(client, parent)).GetProperty("isDeleted").GetBoolean());
        Assert.True((await PullRowAsync(client, assignment)).GetProperty("isDeleted").GetBoolean());
        Assert.Equal(JsonValueKind.Null, (await PullRowAsync(client, child)).GetProperty("data").GetProperty("parentId").ValueKind);
    }

    [Fact]
    public async Task ConcurrentPushesKeepTheNewerTimestamp()
    {
        using var client = await SyncClientAsync();
        var wallet = Guid.CreateVersion7();
        await PushAsync(client, Change("wallet", wallet, WalletData("Original")));
        await Task.WhenAll(
            PushAsync(client, Change("wallet", wallet, WalletData("Earlier"), time: Past.AddSeconds(5))),
            PushAsync(client, Change("wallet", wallet, WalletData("Later"), time: Past.AddSeconds(6))));
        Assert.Equal("Later", (await PullRowAsync(client, wallet)).GetProperty("data").GetProperty("name").GetString());
    }

    [Fact]
    public async Task IdempotencyKeysAreRequiredAndScopedToTheAccountAndPayload()
    {
        using var client = await SyncClientAsync();
        using var other = await SyncClientAsync();
        using var missing = await client.PostAsJsonAsync(SyncPush, new { changes = Array.Empty<object>() });
        Assert.Equal(HttpStatusCode.BadRequest, missing.StatusCode);
        Assert.Equal("invalid_idempotency_key", (await missing.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString());
        using var malformed = await SendPushAsync(client, Guid.NewGuid(), []);
        Assert.Equal(HttpStatusCode.BadRequest, malformed.StatusCode);
        Assert.Equal("invalid_idempotency_key", (await malformed.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString());

        var key = Guid.CreateVersion7();
        var changes = new[] { Change("wallet", Guid.CreateVersion7(), WalletData("Mine")) };
        var otherChanges = new[] { Change("wallet", Guid.CreateVersion7(), WalletData("Theirs")) };
        Assert.Equal("accepted", Status(Assert.Single(await PushWithKeyAsync(client, key, changes))));
        using var conflict = await SendPushAsync(client, key, otherChanges);
        Assert.Equal(HttpStatusCode.Conflict, conflict.StatusCode);
        Assert.Equal("idempotency_key_conflict", (await conflict.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString());
        Assert.Equal("accepted", Status(Assert.Single(await PushWithKeyAsync(other, key, otherChanges))));
    }

    [Fact]
    public async Task IdenticalConcurrentPushesReturnTheStoredResultsAndReplayDoesNotWrite()
    {
        using var client = await SyncClientAsync();
        var key = Guid.CreateVersion7();
        var id = Guid.CreateVersion7();
        var changes = Enumerable.Range(0, 25).Select(index => Change("wallet", index == 0 ? id : Guid.CreateVersion7(),
            WalletData($"Once {index}", type: index == 24 ? "unknown" : "regular"))).ToArray();
        var responses = await Task.WhenAll(PushWithKeyAsync(client, key, changes), PushWithKeyAsync(client, key, changes));
        Assert.All(responses[0][..^1], result => Assert.Equal("accepted", Status(result)));
        Assert.Equal("rejected", Status(responses[0][^1]));
        Assert.Equal(responses[0].Select(r => r.GetRawText()), responses[1].Select(r => r.GetRawText()));
        var updatedAt = (await PullRowAsync(client, id)).GetProperty("updatedAt").GetDateTimeOffset();

        var replay = await PushWithKeyAsync(client, key, changes);
        Assert.Equal(responses[0].Select(r => r.GetRawText()), replay.Select(r => r.GetRawText()));
        Assert.Equal(updatedAt, (await PullRowAsync(client, id)).GetProperty("updatedAt").GetDateTimeOffset());
    }

    [Fact]
    public async Task AnInterruptedPushReplaysOriginalResultsAndKeepsItsFirstClockCutoff()
    {
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        client.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        var key = Guid.CreateVersion7();
        var now = api.Clock.Now;
        var ids = Enumerable.Range(0, 16).Select(_ => Guid.CreateVersion7()).ToArray();
        var category = (await SystemCategoryAsync(client, "expense.other")).Id;
        var changes = ids.Select((id, index) => Change("wallet", id, WalletData($"Pending {index}", type: index == 1 ? "invalid" : "regular"),
                time: now.AddDays(1)))
            .Append(Change("transaction", Guid.CreateVersion7(), TransactionData(ids[1], category))).ToArray();
        await PushAsync(client, Change("wallet", ids[^1], WalletData("Existing before the interrupted push")));
        using var failing = api.Factory.WithWebHostBuilder(builder => builder.ConfigureServices(services =>
            services.AddDbContext<Data.MoneyDbContext>(options => options.AddInterceptors(new FailWalletWrite(
                "Pending 14", () => new InvalidOperationException("Simulated push interruption."))))));
        using var interrupted = await SignInAsync(email, login: true, factory: failing);
        interrupted.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        try
        {
            var failure = await Assert.ThrowsAsync<DbUpdateException>(() => PushWithKeyAsync(interrupted, key, changes));
            Assert.Equal("Simulated push interruption.", failure.InnerException?.Message);
            Assert.Equal("Pending 0", (await PullRowAsync(client, ids[0])).GetProperty("data").GetProperty("name").GetString());

            api.Clock.Now = now.AddSeconds(2);
            Assert.All(await PushAsync(client,
                Change("wallet", ids[0], WalletData("Newer after commit"), time: now.AddSeconds(1)),
                Change("wallet", ids[1], WalletData("Created between attempts"), time: now.AddSeconds(1)),
                Change("wallet", ids[^1], WalletData("Newer before resume"), time: now.AddSeconds(1))),
                result => Assert.Equal("accepted", Status(result)));

            var replay = await PushWithKeyAsync(client, key, changes);
            Assert.All(replay.Where((_, index) => index != 1 && index < ids.Length - 1), result => Assert.Equal("accepted", Status(result)));
            Assert.Equal("invalid_wallet", replay[1].GetProperty("reason").GetString());
            Assert.Equal("dependency_rejected", replay[^1].GetProperty("reason").GetString());
            Assert.Equal("unchanged", Status(replay[^2]));
            Assert.Equal("Newer after commit", (await PullRowAsync(client, ids[0])).GetProperty("data").GetProperty("name").GetString());
            Assert.Equal("Newer before resume", (await PullRowAsync(client, ids[^1])).GetProperty("data").GetProperty("name").GetString());
            Assert.InRange((await PullRowAsync(client, ids[^2])).GetProperty("clientUpdatedAt").GetDateTimeOffset(), now.AddTicks(-9), now);
        }
        finally
        {
            api.Clock.Now = now;
        }
    }

    [Fact]
    public async Task ATemporaryPushConflictReturnsACodeAndCanResumeWithTheSameKey()
    {
        var email = $"{Guid.NewGuid():N}@example.com";
        using var client = await SignInAsync(email);
        client.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        using var conflicting = api.Factory.WithWebHostBuilder(builder => builder.ConfigureServices(services =>
            services.AddDbContext<Data.MoneyDbContext>(options => options.AddInterceptors(new FailWalletWrite(
                "Contended", () => new PostgresException("Simulated serialization failure.", "ERROR", "ERROR", PostgresErrorCodes.SerializationFailure))))));
        using var second = await SignInAsync(email, login: true, factory: conflicting);
        second.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        var key = Guid.CreateVersion7();
        var changes = new[] { Change("wallet", Guid.CreateVersion7(), WalletData("Contended")) };
        using var response = await SendPushAsync(second, key, changes);
        Assert.Equal(HttpStatusCode.Conflict, response.StatusCode);
        Assert.Equal("sync_push_conflict", (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("code").GetString());
        Assert.Equal("accepted", Status(Assert.Single(await PushWithKeyAsync(client, key, changes))));
    }

    private sealed class FailWalletWrite(string walletName, Func<Exception> failure) : DbCommandInterceptor
    {
        public override ValueTask<InterceptionResult<DbDataReader>> ReaderExecutingAsync(DbCommand command,
            CommandEventData eventData, InterceptionResult<DbDataReader> result, CancellationToken cancellationToken = default)
        {
            if (command.CommandText.Contains("INSERT INTO wallets", StringComparison.Ordinal)
                && command.Parameters.Cast<DbParameter>().Any(parameter => Equals(parameter.Value, walletName)))
                throw failure();
            return base.ReaderExecutingAsync(command, eventData, result, cancellationToken);
        }
    }

    private static readonly DateTimeOffset Past = new(2026, 1, 2, 0, 0, 0, TimeSpan.Zero);

    private async Task<HttpClient> SyncClientAsync()
    {
        var client = await SignInAsync();
        client.DefaultRequestHeaders.Add(AppVersionHeader, "1");
        return client;
    }

    private static object Change(string entity, Guid id, object data, bool deleted = false, DateTimeOffset? time = null) =>
        new { entity, id, clientUpdatedAt = time ?? Past, isDeleted = deleted, data };

    private static object WalletData(string name, string type = "regular", string currency = "VND") =>
        new { name, type, currency, isArchived = false, excludeFromTotal = false };

    private static object CategoryData(string name, Guid? parentId = null) =>
        new { name, parentId, type = "expense", appliesToAllWallets = true };

    private static object TransactionData(Guid walletId, Guid categoryId, Guid? transferDestinationId = null,
        Guid? transferFeeId = null, long amountMinor = 9_007_199_254_740_999, Guid? eventId = null, Guid? participantId = null) =>
        new
        {
            walletId,
            categoryId,
            transferDestinationId,
            transferFeeId,
            amountMinor,
            eventId,
            participantId,
            occurredAt = Past.UtcDateTime,
            localDate = "2026-01-02",
            includeInReports = true,
            reportFlagOverridden = false
        };

    private static Task<JsonElement[]> PushAsync(HttpClient client, params object[] changes) =>
        PushWithKeyAsync(client, Guid.CreateVersion7(), changes);

    private static async Task<JsonElement[]> PushWithKeyAsync(HttpClient client, Guid key, object[] changes)
    {
        using var response = await SendPushAsync(client, key, changes);
        response.EnsureSuccessStatusCode();
        return (await response.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("results").EnumerateArray().ToArray();
    }

    private static async Task<HttpResponseMessage> SendPushAsync(HttpClient client, Guid key, object[] changes)
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, SyncPush) { Content = JsonContent.Create(new { changes }) };
        request.Headers.Add(IdempotencyHeader, key.ToString());
        return await client.SendAsync(request);
    }

    private static string? Status(JsonElement result) => result.GetProperty("status").GetString();

    private static Task<JsonElement> PullSinceAsync(HttpClient client, DateTimeOffset cursor) =>
        client.GetFromJsonAsync<JsonElement>(SyncPull + "?cursor=" + Uri.EscapeDataString(cursor.ToString("O")));

    private static async Task<JsonElement> PullRowAsync(HttpClient client, Guid id) =>
        Assert.Single((await client.GetFromJsonAsync<JsonElement>(SyncPull)).GetProperty("rows").EnumerateArray(),
            row => row.GetProperty("id").GetGuid() == id);
}
