using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.BearerToken;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.WebUtilities;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using OurMoney.Api.Data;

namespace OurMoney.Api.Auth;

public sealed class SessionService(MoneyDbContext db, TimeProvider clock, SignInManager<User> signIn,
    IOptionsMonitor<BearerTokenOptions> bearer, IHttpContextAccessor context)
{
    private const string CookieName = "our-money.refresh";
    private const string SessionClaim = "session_id";
    private static readonly TimeSpan Lifetime = TimeSpan.FromDays(90);
    private HttpContext Http => context.HttpContext!;
    private static CookieOptions Cookie => new()
    {
        Path = "/api/v1/auth",
        HttpOnly = true,
        Secure = true,
        SameSite = SameSiteMode.Strict,
        MaxAge = Lifetime
    };

    private string? CookieHash => Http.Request.Cookies[CookieName] is { Length: 43 } token ? Hash(token) : null;
    private static string Hash(string token) => Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(token)));

    private sealed class ActiveSession
    {
        public required RefreshSession Session { get; init; }
        public required User User { get; init; }
    }

    private IQueryable<ActiveSession> Active =>
        from session in db.RefreshSessions
        join user in db.Users on session.UserId equals user.Id
        where session.RevokedAt == null && session.ExpiresAt > clock.GetUtcNow()
            && user.EmailConfirmed && session.SecurityStamp == user.SecurityStamp
        select new ActiveSession { Session = session, User = user };

    public Task<bool> IsActiveAsync(CancellationToken ct) =>
        Guid.TryParse(Http.User.FindFirstValue(SessionClaim), out var id)
            ? Active.AnyAsync(s => s.Session.Id == id && s.User.Id == db.OwnerId, ct)
            : Task.FromResult(false);

    public Task<SessionResponse> StartAsync(User user, CancellationToken ct)
    {
        var session = new RefreshSession { UserId = user.Id, SecurityStamp = user.SecurityStamp! };
        db.RefreshSessions.Add(session);
        return IssueAsync(session, user, ct);
    }

    public async Task<SessionResponse?> RefreshAsync(CancellationToken ct)
    {
        if (CookieHash is not { } hash) return null;
        var match = await Active.SingleOrDefaultAsync(s => s.Session.TokenHash == hash, ct);
        if (match is null) return null;
        try
        {
            return await IssueAsync(match.Session, match.User, ct);
        }
        catch (DbUpdateConcurrencyException)
        {
            // A concurrent refresh or logout consumed the same credential.
            return null;
        }
    }

    public async Task LogoutAsync(CancellationToken ct)
    {
        if (CookieHash is { } hash)
        {
            await db.RefreshSessions.Where(s => s.TokenHash == hash && s.RevokedAt == null)
                .ExecuteUpdateAsync(setters => setters.SetProperty(s => s.RevokedAt, clock.GetUtcNow()), ct);
        }
        Http.Response.Cookies.Delete(CookieName, Cookie);
    }

    private async Task<SessionResponse> IssueAsync(RefreshSession session, User user, CancellationToken ct)
    {
        var token = WebEncoders.Base64UrlEncode(RandomNumberGenerator.GetBytes(32));
        session.TokenHash = Hash(token);
        session.ExpiresAt = clock.GetUtcNow() + Lifetime;
        await db.SaveChangesAsync(ct);

        const string scheme = BearerTokenDefaults.AuthenticationScheme;
        var options = bearer.Get(scheme);
        var principal = await signIn.CreateUserPrincipalAsync(user);
        ((ClaimsIdentity)principal.Identity!).AddClaim(new Claim(SessionClaim, session.Id.ToString()));
        var properties = new AuthenticationProperties { ExpiresUtc = clock.GetUtcNow() + options.BearerTokenExpiration };
        var ticket = new AuthenticationTicket(principal, properties, scheme);
        Http.Response.Cookies.Append(CookieName, token, Cookie);
        return new SessionResponse(user.Id, user.Email!, "Bearer", options.BearerTokenProtector.Protect(ticket),
            (int)options.BearerTokenExpiration.TotalSeconds);
    }
}
