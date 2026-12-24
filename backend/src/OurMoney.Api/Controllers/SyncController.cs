using System.Globalization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Options;
using Npgsql;
using OurMoney.Api.Sync;

namespace OurMoney.Api.Controllers;

[Route("api/v1/sync")]
public sealed class SyncController(SyncPullService reader, SyncPushService writer, IOptions<SyncOptions> options)
    : MoneyController
{
    public const string VersionHeader = "X-App-Version";
    public const string IdempotencyHeader = "Idempotency-Key";

    [HttpGet("pull")]
    public async Task<ActionResult<SyncSnapshot>> PullAsync([FromQuery] DateTimeOffset? cursor, CancellationToken ct)
    {
        if (CheckVersion() is { } error) return error;
        try
        {
            var snapshot = await reader.PullAsync(cursor, ct);
            return snapshot is null ? AccountUnavailable() : snapshot;
        }
        catch (PostgresException databaseError) when (databaseError.SqlState == PostgresErrorCodes.LockNotAvailable)
        {
            return SyncProblem(StatusCodes.Status409Conflict, "sync_pull_busy", "A write is in progress. Pull again with the same cursor.");
        }
    }

    [HttpPost("push")]
    public async Task<ActionResult<SyncPushResult>> PushAsync(SyncPush push, CancellationToken ct)
    {
        if (CheckVersion() is { } error) return error;
        var header = Request.Headers[IdempotencyHeader];
        if (header.Count != 1 || !Guid.TryParseExact(header[0], "D", out var key) || !SyncPushService.IsVersion7(key))
            return InvalidHeader(IdempotencyHeader, "invalid_idempotency_key", "Supply one UUIDv7 idempotency key.");

        try
        {
            var (result, keyConflict) = await writer.PushAsync(key, push.Changes, ct);
            if (keyConflict)
                return SyncProblem(StatusCodes.Status409Conflict, "idempotency_key_conflict", "The idempotency key belongs to a different change list.");
            return result is null ? AccountUnavailable() : result;
        }
        catch (Exception databaseError) when (SyncPushService.IsConcurrent(databaseError))
        {
            return SyncProblem(StatusCodes.Status409Conflict, "sync_push_conflict", "A concurrent write interrupted the push. Retry with the same key and changes.");
        }
    }

    private ObjectResult AccountUnavailable() => SyncProblem(StatusCodes.Status403Forbidden, "account_unavailable", "The account is unavailable.");

    private ObjectResult SyncProblem(int status, string code, string title) => Problem(statusCode: status,
        title: title, extensions: new Dictionary<string, object?> { ["code"] = code });

    private ActionResult InvalidHeader(string header, string code, string detail) => ValidationProblem(new ValidationProblemDetails(
        new Dictionary<string, string[]> { [header] = [detail] })
    {
        Status = StatusCodes.Status400BadRequest,
        Extensions = { ["code"] = code }
    });

    private ActionResult? CheckVersion()
    {
        var header = Request.Headers[VersionHeader];
        if (header.Count != 1 || !int.TryParse(header[0], NumberStyles.None, CultureInfo.InvariantCulture, out var version) || version < 1)
            return InvalidHeader(VersionHeader, "invalid_app_version", "Supply one positive Android build number.");

        return version >= options.Value.MinimumAppVersion ? null : Problem(statusCode: StatusCodes.Status403Forbidden,
            title: "Update the app to sync.", extensions: new Dictionary<string, object?>
            {
                ["code"] = "app_update_required",
                ["minimumAppVersion"] = options.Value.MinimumAppVersion
            });
    }
}
