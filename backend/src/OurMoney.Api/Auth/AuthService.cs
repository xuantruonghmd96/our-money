using System.Security.Cryptography;
using Google.Apis.Auth;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Npgsql;
using OurMoney.Api.Data;

namespace OurMoney.Api.Auth;

public sealed class AuthService(UserManager<User> users, SignInManager<User> signIn, TimeProvider clock,
    MoneyDbContext db, IAuthEmail email, IGoogleVerifier google, IDataProtectionProvider protection,
    IOptions<DataProtectionTokenProviderOptions> tokens, IConfiguration config)
{
    public bool RegistrationEnabled => config.GetValue("Auth:RegistrationEnabled", true);
    public string? GoogleClientId => config["Auth:GoogleClientId"];

    private async Task<User> NewUserWithWalletAsync(string address, CancellationToken ct)
    {
        var user = new User
        {
            Id = Guid.CreateVersion7(),
            ClientUpdatedAt = clock.GetUtcNow().UtcDateTime,
            Email = address,
            EmailConfirmed = true,
            UserName = address,
            CategoryOrder = await SystemCategories.DefaultOrderAsync(db, ct)
        };
        // Identity saves both rows together through the same scoped database context.
        db.Wallets.Add(new Wallet
        {
            OwnerId = user.Id,
            Name = "Leather Wallet",
            Currency = user.BaseCurrency,
            Icon = "basic.wallet",
            ClientUpdatedAt = user.ClientUpdatedAt
        });
        return user;
    }

    private readonly ITimeLimitedDataProtector signupLinks =
        protection.CreateProtector("OurMoney.Signup.v1").ToTimeLimitedDataProtector();

    public async Task<bool> SendVerificationAsync(string address, CancellationToken ct)
    {
        var user = await users.FindByEmailAsync(address);
        if (user is { EmailConfirmed: true } || (user is null && !RegistrationEnabled)) return false;

        // Only the mailbox owner receives the proof. A request never reserves the address.
        var recipient = user?.Email ?? address;
        var token = signupLinks.Protect(recipient, tokens.Value.TokenLifespan);
        await email.SendAsync(recipient, "Verify your Our Money email", $"/verify-email#token={token}", ct);
        return true;
    }

    private async Task<(string? Address, User? Existing)> ReadSignupAsync(string token)
    {
        string address;
        try
        {
            address = signupLinks.Unprotect(token);
        }
        catch (CryptographicException)
        {
            return (null, null);
        }

        var user = await users.FindByEmailAsync(address);
        if (user is { EmailConfirmed: true }) return (null, null);
        return (address, user);
    }

    public async Task<string?> PreviewAsync(string token)
    {
        var (address, existing) = await ReadSignupAsync(token);
        return existing is not null || RegistrationEnabled ? address : null;
    }

    public async Task<User?> VerifyAsync(VerifyEmailRequest request, CancellationToken ct)
    {
        ct.ThrowIfCancellationRequested();
        var (address, existing) = await ReadSignupAsync(request.Token);
        if (address is null) return null;

        if (existing is not null)
        {
            // M0 accounts may already own wallets. Replace any previously chosen password
            // and confirm in the same Identity save, guarded by the concurrency stamp.
            var reset = await users.GeneratePasswordResetTokenAsync(existing);
            existing.EmailConfirmed = true;
            existing.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
            var updated = await users.ResetPasswordAsync(existing, reset, request.Password);
            return updated.Succeeded ? existing : null;
        }

        if (!RegistrationEnabled) return null;
        var user = await NewUserWithWalletAsync(address, ct);
        try
        {
            var result = await users.CreateAsync(user, request.Password);
            return result.Succeeded ? user : null;
        }
        catch (DbUpdateException ex) when (IsDuplicate(ex))
        {
            // Only one concurrent completion can claim the normalized address.
            return null;
        }
    }

    private static bool IsDuplicate(DbUpdateException ex) =>
        ex.InnerException is PostgresException { SqlState: PostgresErrorCodes.UniqueViolation };

    public async Task<User?> CheckPasswordAsync(LoginRequest request)
    {
        var user = await users.FindByEmailAsync(request.Email);
        if (user?.PasswordHash is null)
        {
            users.PasswordHasher.HashPassword(new User(), request.Password);
            return null;
        }

        // Only reveal that confirmation is pending after checking the password.
        if (!user.EmailConfirmed) return await users.CheckPasswordAsync(user, request.Password) ? user : null;
        var result = await signIn.CheckPasswordSignInAsync(user, request.Password, lockoutOnFailure: false);
        return result.Succeeded ? user : null;
    }

    public async Task RequestResetAsync(string address, CancellationToken ct)
    {
        var user = await users.FindByEmailAsync(address);
        if (user is not { EmailConfirmed: true }) return;
        var token = await users.GeneratePasswordResetTokenAsync(user);
        await email.SendAsync(user.Email!, "Reset your Our Money password",
            $"/reset-password#userId={user.Id}&token={Uri.EscapeDataString(token)}", ct);
    }

    public async Task<bool> ResetAsync(ResetRequest request, CancellationToken ct)
    {
        var user = await users.FindByIdAsync(request.UserId.ToString());
        if (user is not { EmailConfirmed: true }) return false;

        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        if (!(await users.ResetPasswordAsync(user, request.Token, request.Password)).Succeeded) return false;
        // Record revocation for cleanup as well as invalidating refresh through Identity's security stamp.
        await db.RefreshSessions.Where(s => s.UserId == user.Id && s.RevokedAt == null)
            .ExecuteUpdateAsync(set => set.SetProperty(s => s.RevokedAt, clock.GetUtcNow()), ct);
        await transaction.CommitAsync(ct);
        return true;
    }

    private async Task<GoogleJsonWebSignature.Payload?> VerifiedGoogleIdentityAsync(string token)
    {
        var claim = await google.VerifyAsync(token);
        return claim is { EmailVerified: true }
            && !string.IsNullOrWhiteSpace(claim.Subject)
            && !string.IsNullOrWhiteSpace(claim.Email) && claim.Email.Length <= 254
            ? claim : null;
    }

    private IQueryable<IdentityUserLogin<Guid>> GoogleLinks =>
        db.UserLogins.IgnoreQueryFilters().Where(l => l.LoginProvider == "Google");

    public async Task<(User? User, int Status)> ReauthenticateGoogleAsync(GoogleReauthRequest request, CancellationToken ct)
    {
        var claim = await VerifiedGoogleIdentityAsync(request.IdToken);
        if (claim is null) return (null, StatusCodes.Status401Unauthorized);

        var user = await db.Users.SingleOrDefaultAsync(u => u.Id == request.ExpectedUserId && u.EmailConfirmed
            && GoogleLinks.Any(l => l.UserId == u.Id && l.ProviderKey == claim.Subject), ct);
        return user is null ? (null, StatusCodes.Status409Conflict) : (user, StatusCodes.Status200OK);
    }

    public async Task<(User? User, int Status)> GoogleAsync(GoogleRequest request, CancellationToken ct)
    {
        var claim = await VerifiedGoogleIdentityAsync(request.IdToken);
        if (claim is null) return (null, StatusCodes.Status401Unauthorized);

        // Anonymous sign-in can look up only the verified provider key. Keep the Live filter on users.
        var linked = await GoogleLinks.SingleOrDefaultAsync(l => l.ProviderKey == claim.Subject, ct);
        if (linked is not null)
        {
            var existing = await users.FindByIdAsync(linked.UserId.ToString());
            return existing is { EmailConfirmed: true } ? (existing, 200) : (null, 401);
        }

        var user = await users.FindByEmailAsync(claim.Email);
        if (user is null && !RegistrationEnabled) return (null, 403);
        if (user is not null && (!user.EmailConfirmed || await GoogleLinks.AnyAsync(l => l.UserId == user.Id, ct)))
            return (null, 409);

        // Google cannot attest to continued ownership of third-party mailboxes.
        if (!claim.Email.EndsWith("@gmail.com", StringComparison.OrdinalIgnoreCase) && string.IsNullOrEmpty(claim.HostedDomain))
        {
            var proof = protection.CreateProtector("GoogleEmail", claim.Subject).ToTimeLimitedDataProtector();
            if (string.IsNullOrEmpty(request.EmailProof))
            {
                var code = proof.Protect(claim.Email, TimeSpan.FromMinutes(30));
                await email.SendAsync(claim.Email, "Confirm your Google sign-in to Our Money", $"/login#proof={code}", ct);
                return (null, 428);
            }
            try
            {
                if (proof.Unprotect(request.EmailProof) != claim.Email) return (null, 401);
            }
            catch (CryptographicException) { return (null, 401); }
        }

        await using var transaction = await db.Database.BeginTransactionAsync(ct);
        try
        {
            if (user is null)
            {
                user = await NewUserWithWalletAsync(claim.Email, ct);
                if (!(await users.CreateAsync(user)).Succeeded) return (null, 409);
            }
            var result = await users.AddLoginAsync(user, new UserLoginInfo("Google", claim.Subject, "Google"));
            if (!result.Succeeded) return (null, 409);
            await transaction.CommitAsync(ct);
            return (user, 200);
        }
        catch (DbUpdateException ex) when (IsDuplicate(ex))
        {
            return (null, 409);
        }
    }
}
