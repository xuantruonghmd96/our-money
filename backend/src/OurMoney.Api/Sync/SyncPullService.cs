using System.Data;
using System.Globalization;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Npgsql;
using OurMoney.Api.Data;

namespace OurMoney.Api.Sync;

public sealed class SyncPullService(MoneyDbContext db, IOptions<SyncOptions> options)
{
    public async Task<SyncSnapshot?> PullAsync(DateTimeOffset? cursor, CancellationToken ct)
    {
        await using var snapshot = await db.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, ct);
        await snapshot.CreateSavepointAsync("open_sync_snapshot", ct);
        // A trigger timestamps a row before commit. Wait for a moment with no active
        // ledger writes before taking the snapshot, so the cursor cannot skip a late commit.
        for (var attempt = 0; ; attempt++)
        {
            try
            {
                await db.Database.ExecuteSqlRawAsync("""
                    LOCK TABLE users, wallets, categories, user_category_settings, category_wallets,
                        events, participants, transactions IN SHARE MODE NOWAIT
                    """, ct);
                break;
            }
            catch (PostgresException error) when (error.SqlState == PostgresErrorCodes.LockNotAvailable && attempt < 3)
            {
                await snapshot.RollbackToSavepointAsync("open_sync_snapshot", ct);
                await Task.Delay(TimeSpan.FromMilliseconds(20 * (attempt + 1)), ct);
            }
        }
        var account = await db.Users.Where(u => u.Id == db.OwnerId).Select(u => new
        {
            u.Id,
            u.ClientUpdatedAt,
            u.UpdatedAt,
            u.BaseCurrency,
            u.WeekStartsOn,
            u.Language,
            u.CategoryOrder
        }).SingleOrDefaultAsync(ct);
        // Release the write-blocking locks. The transaction keeps its MVCC snapshot.
        await snapshot.RollbackToSavepointAsync("open_sync_snapshot", ct);
        await snapshot.ReleaseSavepointAsync("open_sync_snapshot", ct);
        if (account is null) return null;

        var overlap = TimeSpan.FromSeconds(options.Value.PullOverlapSeconds);
        var cutoff = cursor?.UtcDateTime;
        if (cutoff is DateTime time)
            cutoff = time.Ticks >= overlap.Ticks ? time - overlap : DateTime.SpecifyKind(DateTime.MinValue, DateTimeKind.Utc);

        var rows = new List<SyncRow>();
        if (cutoff is null || account.UpdatedAt >= cutoff)
            rows.Add(new("preferences", account.Id, null, account.ClientUpdatedAt, account.UpdatedAt, false,
                new PreferencesData(account.BaseCurrency, (int)account.WeekStartsOn, account.Language, account.CategoryOrder)));

        await ReadAsync(db.Wallets, "wallet", w => new WalletData(w.Name, w.Type, w.Currency, w.IsArchived,
            w.ExcludeFromTotal, w.CreditLimitMinor, w.Icon));
        await ReadAsync(db.Categories, "category", c => new CategoryData(c.Type, c.AppliesToAllWallets, c.Name, c.Icon,
            c.ParentId, c.SystemKey, c.DebtDirection));
        await ReadAsync(db.UserCategorySettings, "categorySetting",
            s => new CategorySettingData(s.CategoryId, s.HiddenFromCreation, s.RestrictSystemWallets));
        await ReadAsync(db.CategoryWallets, "categoryWallet", a => new CategoryWalletData(a.CategoryId, a.WalletId));
        await ReadAsync(db.Events, "event", e => new EventData(e.Name, e.Icon, e.StartDate, e.EndDate, e.Note));
        await ReadAsync(db.Participants, "participant", p => new ParticipantData(p.Name, p.Avatar));
        await ReadAsync(db.Transactions, "transaction", t => new TransactionData(t.WalletId, t.CategoryId, t.AmountMinor,
            t.OccurredAt, t.LocalDate, t.IncludeInReports, t.ReportFlagOverridden, t.Note, t.EventId, t.ParticipantId,
            t.TransferDestinationId, t.TransferFeeId, t.TransferRate?.ToString(CultureInfo.InvariantCulture), t.CreatedBy, t.LastEditedBy, GeneratedNote: t.GeneratedNote),
            ["Live", "VisibleWallet"]);

        await snapshot.CommitAsync(ct);
        return new(rows.Count == 0 ? cursor : new DateTimeOffset(rows.Max(r => r.UpdatedAt)), rows);

        async Task ReadAsync<T>(IQueryable<T> source, string entity, Func<T, object> data, string[]? disabled = null) where T : OwnedRow
        {
            // Keep the Owner filter, including its shared-category policy.
            var query = source.IgnoreQueryFilters(disabled ?? ["Live"]).AsNoTracking();
            if (cutoff is DateTime since) query = query.Where(r => r.UpdatedAt >= since);
            await foreach (var row in query.OrderBy(r => r.Id).AsAsyncEnumerable().WithCancellation(ct))
                rows.Add(new(entity, row.Id, row.OwnerId, row.ClientUpdatedAt, row.UpdatedAt, row.IsDeleted, data(row)));
        }
    }
}
