using System.Buffers;
using System.Data;
using System.Security.Cryptography;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Npgsql;
using OurMoney.Api.Data;

namespace OurMoney.Api.Sync;

public sealed class SyncPushService(MoneyDbContext db, TimeProvider clock, SyncMutations mutations)
{
    private const int RecordsPerCommit = 12;
    private const int ConcurrencyAttempts = 3;

    private sealed record PushPlan(int[][] Units, int[][] RequiredUnits, int CycleCount);

    public async Task<(SyncPushResult? Result, bool KeyConflict)> PushAsync(Guid key, JsonElement[] changes, CancellationToken ct)
    {
        if (!await db.Users.AnyAsync(u => u.Id == db.OwnerId, ct)) return default;
        var fingerprint = Fingerprint(changes);
        var request = await db.SyncPushRequests.AsNoTracking().SingleOrDefaultAsync(r => r.Key == key, ct);
        var inputs = changes.Select(SyncInput.Parse).ToArray();
        if (request is null)
        {
            var receivedAt = AtDatabasePrecision(clock.GetUtcNow().UtcDateTime);
            var (ordered, cycles) = await SyncOrder.PlanAsync(db, inputs, ct);
            var units = cycles.Concat(ordered).ToArray();
            var plan = new PushPlan(units.Select(unit => unit.Inputs.Select(i => i.Index).ToArray()).ToArray(),
                units.Select(unit => unit.RequiredUnits.ToArray()).ToArray(), cycles.Count);
            var serialized = JsonSerializer.Serialize(plan);
            await db.Database.ExecuteSqlInterpolatedAsync($"""
                INSERT INTO sync_push_requests (user_id, idempotency_key, fingerprint, received_at, plan, next_unit)
                VALUES ({db.OwnerId}, {key}, {fingerprint}, {receivedAt}, CAST({serialized} AS jsonb), 0)
                ON CONFLICT (user_id, idempotency_key) DO NOTHING
                """, ct);
            request = await db.SyncPushRequests.AsNoTracking().SingleAsync(r => r.Key == key, ct);
        }
        if (!request.Fingerprint.AsSpan().SequenceEqual(fingerprint)) return (null, true);

        var savedPlan = JsonSerializer.Deserialize<PushPlan>(request.Plan)!;
        var byKey = inputs.ToLookup(i => i.Key);
        var next = request.NextUnit;
        while (next < savedPlan.Units.Length)
        {
            var committed = await CommitChunkAsync(request, savedPlan, inputs, byKey, next, ct);
            if (committed is null) return default;
            next = committed.Value;
        }

        var results = await db.SyncPushResults.Where(r => r.Key == key).OrderBy(r => r.InputIndex)
            .Select(r => new SyncResult(r.InputIndex, r.RecordId, r.Status, r.Reason, r.WalletId, r.LocalDate, r.AmountMinor)).ToListAsync(ct);
        return (new(results), false);
    }

    private async Task<int?> CommitChunkAsync(SyncPushRequest request, PushPlan plan, SyncInput[] inputs,
        ILookup<SyncKey, SyncInput> byKey, int expectedNext, CancellationToken ct)
    {
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
                var push = await db.SyncPushRequests.FromSqlInterpolated($"""
                    SELECT * FROM sync_push_requests
                    WHERE user_id = {db.OwnerId} AND idempotency_key = {request.Key}
                    FOR UPDATE
                    """).AsNoTracking().SingleAsync(ct);
                if (!await db.Users.AnyAsync(u => u.Id == db.OwnerId, ct)) return null;
                if (push.NextUnit == plan.Units.Length) return push.NextUnit;

                var end = push.NextUnit + 1;
                // Category scope and transfer records stay atomic. An indivisible
                // unit larger than the record budget gets its own transaction.
                var count = plan.Units[push.NextUnit].Length;
                while (end < plan.Units.Length && count + plan.Units[end].Length <= RecordsPerCommit)
                    count += plan.Units[end++].Length;
                var dependencyIndexes = plan.RequiredUnits[push.NextUnit..end].SelectMany(ids => ids).Distinct().ToArray();
                var priorFailures = await db.SyncPushResults.Where(r => r.Key == push.Key && r.Status == "rejected"
                        && dependencyIndexes.Contains(r.InputIndex)).Select(r => r.InputIndex).ToListAsync(ct);
                var rejected = priorFailures.ToHashSet();
                var outcomes = new List<SyncResult>();
                for (var index = push.NextUnit; index < end; index++)
                {
                    var unit = plan.Units[index].Select(i => inputs[i]).ToArray();
                    if (index < plan.CycleCount)
                    {
                        foreach (var input in unit)
                        {
                            outcomes.Add(input.Result("rejected", "invalid_dependency"));
                            rejected.Add(input.Index);
                        }
                        continue;
                    }

                    await tx.CreateSavepointAsync("sync_unit", ct);
                    SyncResult[] batch;
                    try
                    {
                        batch = await ApplyUnitAsync(unit, byKey, plan.RequiredUnits[index].Any(rejected.Contains), push.ReceivedAt, ct);
                    }
                    catch (Exception error) when (IsRecordConflict(error))
                    {
                        var reason = error is CategoryReferenceException ? "category_in_use" : "record_conflict";
                        batch = unit.Select(input => input.Result("rejected", reason)).ToArray();
                    }

                    if (batch.Any(r => r.Status == "rejected"))
                        await tx.RollbackToSavepointAsync("sync_unit", ct);
                    await tx.ReleaseSavepointAsync("sync_unit", ct);
                    db.ChangeTracker.Clear();
                    outcomes.AddRange(batch);
                    foreach (var result in batch)
                    {
                        if (result.Status == "rejected") rejected.Add(result.Index);
                    }
                }
                db.SyncPushResults.AddRange(outcomes.Select(r => new SyncPushCheckpoint
                {
                    UserId = db.OwnerId,
                    Key = push.Key,
                    InputIndex = r.Index,
                    RecordId = r.Id,
                    Status = r.Status,
                    Reason = r.Reason,
                    WalletId = r.WalletId,
                    LocalDate = r.LocalDate,
                    AmountMinor = r.AmountMinor
                }));
                await db.SaveChangesAsync(ct);
                await db.SyncPushRequests.Where(r => r.Key == push.Key)
                    .ExecuteUpdateAsync(set => set.SetProperty(r => r.NextUnit, end), ct);
                await tx.CommitAsync(ct);
                db.ChangeTracker.Clear();
                return end;
            }
            catch (Exception error) when (IsConcurrent(error))
            {
                // A simultaneous retry may have committed a chunk while our snapshot waited for the lock.
                db.ChangeTracker.Clear();
                var progress = await db.SyncPushRequests.Where(r => r.Key == request.Key)
                    .Select(r => (int?)r.NextUnit).SingleOrDefaultAsync(ct);
                if (progress is null || progress > expectedNext) return progress;
                if (attempt == ConcurrencyAttempts) throw;
            }
        }
    }

    private async Task<SyncResult[]> ApplyUnitAsync(SyncInput[] unit, ILookup<SyncKey, SyncInput> byKey,
        bool dependencyRejected, DateTime now, CancellationToken ct)
    {
        var failure = unit.FirstOrDefault(input => !IsVersion7(input.Key.Id)
            || input.Data is null || input.ClientUpdatedAt == default || byKey[input.Key].Skip(1).Any());
        if (failure is not null)
            return Reject(unit, failure, byKey[failure.Key].Skip(1).Any() ? "duplicate_record" : "invalid_record");

        if (dependencyRejected) return Reject(unit, unit[0], "dependency_rejected");

        if (unit[0].Key.Entity == "transaction")
            return await mutations.ApplyTransactionsAsync(unit, byKey, now, ct);

        var results = new List<SyncResult>(unit.Length);
        foreach (var input in unit)
        {
            var (status, reason) = await mutations.ApplyAsync(input, Timestamp(input, now), ct);
            if (reason is not null) return Reject(unit, input, reason);
            if (status == "accepted") await db.SaveChangesAsync(ct);
            results.Add(input.Result(status));
        }
        if (results.Any(r => r.Status == "accepted") && !await mutations.HasValidCategoryScopeAsync(unit, ct))
            return Reject(unit, unit[0], "invalid_wallet_scope");
        return results.ToArray();
    }

    internal static SyncResult[] Reject(SyncInput[] unit, SyncInput failure, string reason) =>
        unit.Select(input => input.Result("rejected",
            input.Key == failure.Key ? reason : "dependency_rejected")).ToArray();

    internal static DateTime Timestamp(SyncInput input, DateTime now) =>
        input.ClientUpdatedAt.UtcDateTime < now ? AtDatabasePrecision(input.ClientUpdatedAt.UtcDateTime) : now;

    private static DateTime AtDatabasePrecision(DateTime timestamp) =>
        new(timestamp.Ticks - timestamp.Ticks % TimeSpan.TicksPerMicrosecond, DateTimeKind.Utc);

    internal static bool IsVersion7(Guid id) => id.Version == 7 && id.Variant is >= 8 and <= 11;

    internal static bool IsConcurrent(Exception error)
    {
        // Npgsql's execution strategy can wrap the EF write exception as a transient failure.
        for (Exception? current = error; current is not null; current = current.InnerException)
        {
            if (current is DbUpdateConcurrencyException or PostgresException
                { SqlState: PostgresErrorCodes.SerializationFailure or PostgresErrorCodes.DeadlockDetected }) return true;
        }
        return false;
    }

    private static bool IsRecordConflict(Exception error) => error is CategoryReferenceException ||
        error is DbUpdateException
        {
            InnerException: PostgresException
            { SqlState: PostgresErrorCodes.UniqueViolation or PostgresErrorCodes.ForeignKeyViolation or PostgresErrorCodes.CheckViolation }
        };

    private static byte[] Fingerprint(JsonElement[] changes)
    {
        var buffer = new ArrayBufferWriter<byte>();
        using (var writer = new Utf8JsonWriter(buffer))
        {
            writer.WriteStartArray();
            foreach (var change in changes) WriteValue(writer, change);
            writer.WriteEndArray();
        }
        return SHA256.HashData(buffer.WrittenSpan);

        static void WriteValue(Utf8JsonWriter writer, JsonElement value)
        {
            switch (value.ValueKind)
            {
                case JsonValueKind.Object:
                    writer.WriteStartObject();
                    foreach (var property in value.EnumerateObject().OrderBy(p => p.Name, StringComparer.Ordinal))
                    {
                        writer.WritePropertyName(property.Name);
                        WriteValue(writer, property.Value);
                    }
                    writer.WriteEndObject();
                    break;
                case JsonValueKind.Array:
                    writer.WriteStartArray();
                    foreach (var item in value.EnumerateArray()) WriteValue(writer, item);
                    writer.WriteEndArray();
                    break;
                default:
                    value.WriteTo(writer);
                    break;
            }
        }
    }
}
