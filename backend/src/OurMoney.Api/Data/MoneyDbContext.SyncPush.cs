using Microsoft.EntityFrameworkCore;

namespace OurMoney.Api.Data;

// Server-only metadata. It follows the account's lifecycle and never enters a pull.
internal sealed class SyncPushRequest
{
    public Guid UserId { get; init; }
    public Guid Key { get; init; }
    public required byte[] Fingerprint { get; init; }
    public DateTime ReceivedAt { get; init; }
    public required string Plan { get; init; }
    public int NextUnit { get; set; }
}

internal sealed class SyncPushCheckpoint
{
    public Guid UserId { get; init; }
    public Guid Key { get; init; }
    public int InputIndex { get; init; }
    public Guid? RecordId { get; init; }
    public required string Status { get; init; }
    public string? Reason { get; init; }
    public Guid? WalletId { get; init; }
    public DateOnly? LocalDate { get; init; }
    public long? AmountMinor { get; init; }
}

public sealed partial class MoneyDbContext
{
    private void ConfigureSyncPush(ModelBuilder model)
    {
        var requests = model.Entity<SyncPushRequest>();
        requests.ToTable("sync_push_requests");
        requests.HasKey(r => new { r.UserId, r.Key });
        requests.Property(r => r.UserId).HasColumnName("user_id");
        requests.Property(r => r.Key).HasColumnName("idempotency_key");
        requests.Property(r => r.Fingerprint).HasColumnName("fingerprint");
        requests.Property(r => r.ReceivedAt).HasColumnName("received_at");
        requests.Property(r => r.Plan).HasColumnName("plan").HasColumnType("jsonb");
        requests.Property(r => r.NextUnit).HasColumnName("next_unit");
        requests.HasOne<User>().WithMany().HasForeignKey(r => r.UserId).OnDelete(DeleteBehavior.Cascade);
        requests.HasQueryFilter("Owner", r => r.UserId == CurrentOwnerId);

        var results = model.Entity<SyncPushCheckpoint>();
        results.ToTable("sync_push_results");
        results.HasKey(r => new { r.UserId, r.Key, r.InputIndex });
        results.Property(r => r.UserId).HasColumnName("user_id");
        results.Property(r => r.Key).HasColumnName("idempotency_key");
        results.Property(r => r.InputIndex).HasColumnName("input_index");
        results.Property(r => r.RecordId).HasColumnName("record_id");
        results.Property(r => r.Status).HasColumnName("status");
        results.Property(r => r.Reason).HasColumnName("reason");
        results.Property(r => r.WalletId).HasColumnName("wallet_id");
        results.Property(r => r.LocalDate).HasColumnName("local_date");
        results.Property(r => r.AmountMinor).HasColumnName("amount_minor");
        results.HasOne<SyncPushRequest>().WithMany().HasForeignKey(r => new { r.UserId, r.Key }).OnDelete(DeleteBehavior.Cascade);
        results.HasQueryFilter("Owner", r => r.UserId == CurrentOwnerId);
    }
}
