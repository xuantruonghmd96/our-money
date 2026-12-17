using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Npgsql;
using OurMoney.Api.Data;

namespace OurMoney.Api.Auth;

public sealed class AuthService(UserManager<User> userManager, SignInManager<User> signIn, TimeProvider clock)
{
    public async Task<(IdentityResult Result, User? User)> SignUpAsync(
        string email, string password, CancellationToken cancellationToken)
    {
        cancellationToken.ThrowIfCancellationRequested();
        var user = new User
        {
            ClientUpdatedAt = clock.GetUtcNow().UtcDateTime,
            Email = email,
            UserName = email
        };

        try
        {
            var result = await userManager.CreateAsync(user, password);
            return (result, result.Succeeded ? user : null);
        }
        catch (DbUpdateException ex) when (ex.InnerException is PostgresException
        {
            SqlState: PostgresErrorCodes.UniqueViolation,
            ConstraintName: "ux_users_normalized_email" or "ux_users_normalized_user_name"
        })
        {
            // Concurrent registrations can both pass the Identity uniqueness checks.
            return (IdentityResult.Failed(userManager.ErrorDescriber.DuplicateEmail(email)), null);
        }
    }

    public async Task<User?> LogInAsync(string email, string password, CancellationToken cancellationToken)
    {
        var user = await userManager.FindByEmailAsync(email);
        if (user is null)
        {
            // Do comparable password work for unknown addresses.
            userManager.PasswordHasher.HashPassword(new User(), password);
            return null;
        }

        var result = await signIn.CheckPasswordSignInAsync(user, password, lockoutOnFailure: false);
        if (!result.Succeeded)
        {
            return null;
        }

        // Identity can rehash during verification. Reject a concurrent account change before issuing a token.
        var current = await userManager.Users.AnyAsync(u =>
            u.Id == user.Id && u.NormalizedEmail == user.NormalizedEmail &&
            u.ConcurrencyStamp == user.ConcurrencyStamp, cancellationToken);
        return current ? user : null;
    }
}
