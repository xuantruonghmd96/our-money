using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;

namespace OurMoney.Api.Data;

// Keep normal queries owner-scoped. Only Identity's pre-sign-in lookups need a cross-owner match.
public sealed class MoneyUserStore(MoneyDbContext db, IdentityErrorDescriber errors)
    : UserOnlyStore<User, MoneyDbContext, Guid>(db, errors)
{
    public override Task<User?> FindByEmailAsync(string normalizedEmail, CancellationToken cancellationToken = default) =>
        Context.LoginByEmail(normalizedEmail).SingleOrDefaultAsync(cancellationToken);

    public override Task<User?> FindByNameAsync(string normalizedUserName, CancellationToken cancellationToken = default) =>
        Context.Users.IgnoreQueryFilters(["Owner"])
            .SingleOrDefaultAsync(u => u.NormalizedUserName == normalizedUserName, cancellationToken);
}
