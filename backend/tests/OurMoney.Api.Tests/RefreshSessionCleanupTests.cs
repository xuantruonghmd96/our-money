using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Auth;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

public class RefreshSessionCleanupTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    [Theory]
    [InlineData("2026-12-21T01:59:59Z", "2026-12-14T02:00:00Z")]
    [InlineData("2026-12-21T02:00:00Z", "2026-12-21T02:00:00Z")]
    [InlineData("2026-12-23T09:00:00+07:00", "2026-12-21T02:00:00Z")]
    [InlineData("2026-12-28T08:59:59+07:00", "2026-12-21T02:00:00Z")]
    public void UsesMostRecentMondayAtTwoUtc(string now, string expected)
    {
        Assert.Equal(DateTimeOffset.Parse(expected), RefreshSessionCleanupService.LastScheduledRun(DateTimeOffset.Parse(now)));
    }

    [Fact]
    public async Task PurgeBatchesOldSessionsPreservesRecentRowsAndIsIdempotent()
    {
        await using var db = api.OpenDatabase();
        const string email = "cleanup@example.com";
        var user = new User
        {
            Email = email,
            NormalizedEmail = email.ToUpperInvariant(),
            UserName = email,
            NormalizedUserName = email.ToUpperInvariant(),
            SecurityStamp = Guid.NewGuid().ToString(),
            ClientUpdatedAt = DateTime.UtcNow
        };
        db.Users.Add(user);
        var scheduled = DateTimeOffset.Parse("2026-12-21T02:00:00Z");
        var cutoff = scheduled.AddDays(-7);
        var future = scheduled.AddDays(30);
        RefreshSession Session(DateTimeOffset expiry, DateTimeOffset? revoked = null) => new()
        {
            UserId = user.Id,
            SecurityStamp = user.SecurityStamp!,
            TokenHash = Guid.NewGuid().ToString(),
            ExpiresAt = expiry,
            RevokedAt = revoked
        };
        var keep = new[] { Session(future), Session(cutoff.AddSeconds(1)), Session(future, cutoff.AddSeconds(1)) };
        db.AddRange(keep);
        db.AddRange(Enumerable.Range(0, 1000).Select(_ => Session(cutoff)));
        db.Add(Session(future, cutoff));
        await db.SaveChangesAsync();

        Assert.Equal(1001, await RefreshSessionCleanupService.PurgeAsync(db, scheduled, default));
        Assert.Equal(0, await RefreshSessionCleanupService.PurgeAsync(db, scheduled, default));
        Assert.Equal(keep.Select(s => s.Id).Order(), (await db.RefreshSessions.Select(s => s.Id).ToListAsync()).Order());
    }
}
