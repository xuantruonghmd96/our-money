namespace OurMoney.Api.Data;

// Server-only authentication state, never synced to clients.
public sealed class RefreshSession
{
    public Guid Id { get; init; }
    public Guid UserId { get; init; }
    public required string SecurityStamp { get; init; }
    public string TokenHash { get; set; } = null!;
    public DateTimeOffset ExpiresAt { get; set; }
    public DateTimeOffset? RevokedAt { get; set; }
}
