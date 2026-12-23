using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Auth;

public sealed class RefreshSessionCleanupService(IServiceScopeFactory scopes, TimeProvider clock,
    ILogger<RefreshSessionCleanupService> logger) : BackgroundService
{
    public static DateTimeOffset LastScheduledRun(DateTimeOffset now)
    {
        var utc = now.ToUniversalTime();
        var daysSinceMonday = ((int)utc.DayOfWeek + 6) % 7;
        var monday = new DateTimeOffset(utc.Date, TimeSpan.Zero).AddDays(-daysSinceMonday).AddHours(2);
        return monday > utc ? monday.AddDays(-7) : monday;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        // Reapply the last Monday's cutoff on startup in case the host slept through it.
        while (!stoppingToken.IsCancellationRequested)
        {
            var scheduled = LastScheduledRun(clock.GetUtcNow());
            var started = clock.GetTimestamp();
            try
            {
                await using var scope = scopes.CreateAsyncScope();
                var db = scope.ServiceProvider.GetRequiredService<MoneyDbContext>();
                var count = await PurgeAsync(db, scheduled, stoppingToken);
                logger.LogInformation("Removed {Count} old refresh sessions in {Duration}", count, clock.GetElapsedTime(started));
            }
            catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
            {
                logger.LogError(ex, "Refresh session cleanup failed. Retrying in one hour.");
                await Task.Delay(TimeSpan.FromHours(1), clock, stoppingToken);
                continue;
            }

            var remaining = scheduled.AddDays(7) - clock.GetUtcNow();
            if (remaining > TimeSpan.Zero) await Task.Delay(remaining, clock, stoppingToken);
        }
    }

    public static async Task<int> PurgeAsync(MoneyDbContext db, DateTimeOffset scheduled, CancellationToken ct)
    {
        const int batchSize = 1000;
        var cutoff = scheduled.AddDays(-7);
        var total = 0;
        int removed;
        do
        {
            removed = await db.RefreshSessions
                .Where(s => s.ExpiresAt <= cutoff || s.RevokedAt <= cutoff)
                .OrderBy(s => s.Id).Take(batchSize).ExecuteDeleteAsync(ct);
            total += removed;
        }
        while (removed == batchSize);
        return total;
    }
}
