using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using Google.Apis.Auth;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using OurMoney.Api.Auth;
using OurMoney.Api.Core;
using OurMoney.Api.Data;
using Xunit;

namespace OurMoney.Api.Tests;

public class AuthTests(ApiFixture api) : IClassFixture<ApiFixture>
{
    private const string Auth = "/api/v1/auth/";
    private static readonly WebApplicationFactoryClientOptions Options = new()
    {
        BaseAddress = new Uri("https://localhost"),
        HandleCookies = false
    };
    private static LoginRequest Credentials() => new() { Email = $"{Guid.NewGuid():N}@gmail.com", Password = "a test password" };

    private static async Task<HttpResponseMessage> Post(HttpClient client, string path, object body, HttpStatusCode status = HttpStatusCode.NoContent)
    {
        var response = await client.PostAsJsonAsync(Auth + path, body);
        Assert.Equal(status, response.StatusCode);
        return response;
    }

    private static string Cookie(HttpResponseMessage response) => response.Headers.GetValues("Set-Cookie").Single().Split(';')[0];

    private static async Task<HttpResponseMessage> WithCookie(HttpClient client, string cookie, string path = "refresh")
    {
        using var request = new HttpRequestMessage(HttpMethod.Post, Auth + path);
        request.Headers.Add("Cookie", cookie);
        return await client.SendAsync(request);
    }

    private async Task<HttpResponseMessage> Register(HttpClient client, LoginRequest credentials)
    {
        await Post(client, "signup", new { credentials.Email });
        return await Post(client, "verify-email", new { token = api.Mail.SignupToken(credentials.Email), credentials.Password }, HttpStatusCode.OK);
    }

    [Fact]
    public async Task RequestingSignupNeverReservesTheEmailOrStoresAnUnverifiedPassword()
    {
        using var client = api.Factory.CreateClient(Options);
        var account = Credentials();
        await Post(client, "signup", new { account.Email });
        await Post(client, "signup", new { email = account.Email.ToUpperInvariant() });
        await Post(client, "signup", account, HttpStatusCode.BadRequest);
        await using var db = api.OpenDatabase();
        Assert.False(await db.Users.AnyAsync(u => u.NormalizedEmail == account.Email.ToUpperInvariant()));
    }

    private sealed class UnavailableMail : IAuthEmail
    {
        public Task SendAsync(string address, string subject, string path, CancellationToken ct) =>
            throw new AuthProviderException();
    }

    [Fact]
    public async Task DeliveryFailureAllowsSignupToBeRetried()
    {
        await using var host = api.Factory.WithWebHostBuilder(b =>
            b.ConfigureServices(services => services.AddSingleton<IAuthEmail, UnavailableMail>()));
        using var broken = host.CreateClient(Options);
        var account = Credentials();
        await Post(broken, "signup", new { account.Email }, HttpStatusCode.ServiceUnavailable);
        await using var db = api.OpenDatabase();
        Assert.False(await db.Users.AnyAsync(u => u.Email == account.Email));
        using var regular = api.Factory.CreateClient(Options);
        await Register(regular, account);
    }

    [Fact]
    public async Task ConfirmationRequiredAndLinksArePurposeBoundAndSingleUse()
    {
        using var client = api.Factory.CreateClient(Options);
        var account = Credentials();
        var signup = await Post(client, "signup", new { account.Email });
        Assert.False(signup.Headers.Contains("Set-Cookie"));
        await Post(client, "login", account, HttpStatusCode.Unauthorized);
        var first = api.Mail.SignupToken(account.Email);
        await Post(client, "resend-verification", new { account.Email });
        var token = api.Mail.SignupToken(account.Email);
        Assert.NotEqual(first, token);
        await Post(client, "verify-email/preview", new { token = "bad" }, HttpStatusCode.BadRequest);
        var preview = await Post(client, "verify-email/preview", new { token }, HttpStatusCode.OK);
        Assert.Equal(account.Email, (await preview.Content.ReadFromJsonAsync<EmailRequest>())!.Email);
        await Post(client, "verify-email", new { token, password = "short" }, HttpStatusCode.BadRequest);
        await Post(client, "verify-email", new { token = "bad", account.Password }, HttpStatusCode.BadRequest);
        await using var db = api.OpenDatabase();
        Assert.False(await db.Users.AnyAsync(u => u.Email == account.Email));
        var result = await Post(client, "verify-email", new { token, account.Password }, HttpStatusCode.OK);
        var session = (await result.Content.ReadFromJsonAsync<SessionResponse>())!;
        Assert.Equal(account.Email, session.Email);
        await Post(client, "verify-email/preview", new { token }, HttpStatusCode.BadRequest);
        foreach (var used in new[] { token, first })
            await Post(client, "verify-email", new { token = used, password = "another password" }, HttpStatusCode.BadRequest);
        await Post(client, "reset-password", new { session.UserId, token, password = "new password" }, HttpStatusCode.BadRequest);
        await Post(client, "login", account, HttpStatusCode.OK);
        await Post(client, "forgot-password", new { Credentials().Email });
        await Post(client, "resend-verification", new { account.Email });
        Assert.Equal(token, api.Mail.SignupToken(account.Email));
    }

    [Fact]
    public async Task ConcurrentLinksCreateOnlyOneConfirmedUser()
    {
        using var client = api.Factory.CreateClient(Options);
        var account = Credentials();
        await Post(client, "signup", new { account.Email });
        var first = api.Mail.SignupToken(account.Email);
        await Post(client, "signup", new { account.Email });
        var second = api.Mail.SignupToken(account.Email);
        var results = await Task.WhenAll(new[] { first, second }.Select(token =>
            client.PostAsJsonAsync(Auth + "verify-email", new { token, account.Password })));
        Assert.Single(results, r => r.StatusCode == HttpStatusCode.OK);
        Assert.Single(results, r => r.StatusCode == HttpStatusCode.BadRequest);
        await using var db = api.OpenDatabase();
        var user = await db.Users.SingleAsync(u => u.Email == account.Email);
        Assert.True(user.EmailConfirmed);
        await using var owned = api.OpenDatabase(user.Id);
        Assert.Equal("Leather Wallet", (await owned.Wallets.SingleAsync()).Name);
    }

    [Fact]
    public async Task ExpiredConfirmationAndResetLinksFail()
    {
        await using var host = api.Factory.WithWebHostBuilder(b => b.ConfigureServices(services =>
            services.Configure<DataProtectionTokenProviderOptions>(o => o.TokenLifespan = TimeSpan.FromMinutes(-1))));
        using var client = host.CreateClient(Options);
        using var regular = api.Factory.CreateClient(Options);
        var account = Credentials();
        await Post(client, "signup", new { account.Email });
        var token = api.Mail.SignupToken(account.Email);
        await Post(client, "verify-email/preview", new { token }, HttpStatusCode.BadRequest);
        await Post(client, "verify-email", new { token, account.Password }, HttpStatusCode.BadRequest);
        await Register(regular, account);
        await Post(client, "forgot-password", new { account.Email });
        var link = api.Mail.Link(account.Email);
        await Post(client, "reset-password", new { link.UserId, link.Token, password = "new password" }, HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task ResetRevokesAllRefreshSessionsButKeepsIssuedJwtValid()
    {
        using var client = api.Factory.CreateClient(Options);
        var account = Credentials();
        var login = await Register(client, account);
        var second = await Post(client, "login", account, HttpStatusCode.OK);
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer",
            (await login.Content.ReadFromJsonAsync<SessionResponse>())!.AccessToken);
        await Post(client, "forgot-password", new { account.Email });
        var link = api.Mail.Link(account.Email);
        var reset = new { link.UserId, link.Token, password = "new password" };
        await Post(client, "reset-password", reset);
        await Post(client, "reset-password", reset, HttpStatusCode.BadRequest);
        await Post(client, "login", account, HttpStatusCode.Unauthorized);
        await Post(client, "login", new { account.Email, reset.password }, HttpStatusCode.OK);
        Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/v1/wallets")).StatusCode);
        await using var db = api.OpenDatabase();
        Assert.Equal(2, await db.RefreshSessions.CountAsync(s => s.UserId == link.UserId && s.RevokedAt != null));
        foreach (var session in new[] { login, second })
            Assert.Equal(HttpStatusCode.Unauthorized, (await WithCookie(client, Cookie(session))).StatusCode);
    }

    [Fact]
    public async Task RecoverySendsNoEmailForUnknownUnconfirmedOrDeletedAccounts()
    {
        using var client = api.Factory.CreateClient(Options);
        using var scope = api.Factory.Services.CreateScope();
        var users = scope.ServiceProvider.GetRequiredService<UserManager<User>>();
        var unknown = Credentials().Email;
        var unconfirmed = new User { Email = Credentials().Email };
        var deleted = new User { Email = Credentials().Email, EmailConfirmed = true };
        foreach (var user in new[] { unconfirmed, deleted })
        {
            user.UserName = user.Email;
            user.ClientUpdatedAt = DateTime.UtcNow;
            Assert.True((await users.CreateAsync(user, "a test password")).Succeeded);
        }

        deleted.IsDeleted = true;
        Assert.True((await users.UpdateAsync(deleted)).Succeeded);

        foreach (var address in new[] { unknown, unconfirmed.Email!, deleted.Email! })
        {
            await Post(client, "forgot-password", new { email = address });
            Assert.False(api.Mail.HasMailFor(address));
        }
    }

    [Fact]
    public async Task DeletedAccountCannotRefresh()
    {
        using var client = api.Factory.CreateClient(Options);
        var account = Credentials();
        var login = await Register(client, account);
        await using var db = api.OpenDatabase();
        var user = await db.Users.SingleAsync(u => u.Email == account.Email);
        user.IsDeleted = true;
        await db.SaveChangesAsync();
        Assert.Equal(HttpStatusCode.Unauthorized, (await WithCookie(client, Cookie(login))).StatusCode);
    }

    [Fact]
    public async Task RefreshRotatesOnceSlidesExpiryAndLogoutOnlyRevokesRefresh()
    {
        using var client = api.Factory.CreateClient(Options);
        var now = api.Clock.Now;
        try
        {
            api.Clock.Now = now.AddDays(-31);
            var login = await Register(client, Credentials());
            var header = login.Headers.GetValues("Set-Cookie").Single();
            foreach (var flag in new[] { "httponly", "secure", "samesite=strict", "max-age=2592000" })
                Assert.Contains(flag, header, StringComparison.OrdinalIgnoreCase);
            api.Clock.Now = now.AddDays(-2);
            var attempts = await Task.WhenAll(WithCookie(client, Cookie(login)), WithCookie(client, Cookie(login)));
            var next = Assert.Single(attempts, a => a.StatusCode == HttpStatusCode.OK);
            Assert.Single(attempts, a => a.StatusCode == HttpStatusCode.Unauthorized);
            Assert.NotEqual(Cookie(login), Cookie(next));
            api.Clock.Now = now;
            var current = await WithCookie(client, Cookie(next));
            Assert.Equal(HttpStatusCode.OK, current.StatusCode);
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer",
                (await current.Content.ReadFromJsonAsync<SessionResponse>())!.AccessToken);
            Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/v1/wallets")).StatusCode);
            var logout = await WithCookie(client, Cookie(current), "logout");
            Assert.Equal(HttpStatusCode.NoContent, logout.StatusCode);
            Assert.Equal(HttpStatusCode.Unauthorized, (await WithCookie(client, Cookie(current))).StatusCode);
            Assert.Equal(HttpStatusCode.OK, (await client.GetAsync("/api/v1/wallets")).StatusCode);
            var another = await Register(client, Credentials());
            api.Clock.Now = now.AddDays(30);
            Assert.Equal(HttpStatusCode.Unauthorized, (await WithCookie(client, Cookie(another))).StatusCode);
        }
        finally { api.Clock.Now = now; }
    }

    private sealed class GoogleStub(string email) : IGoogleVerifier
    {
        public Task<GoogleJsonWebSignature.Payload?> VerifyAsync(string token) =>
            Task.FromResult<GoogleJsonWebSignature.Payload?>(new GoogleJsonWebSignature.Payload
            {
                Subject = token,
                Email = email,
                EmailVerified = token != "unverified"
            });
    }

    private WebApplicationFactory<Program> GoogleHost(string email, bool registration = true) =>
        api.Factory.WithWebHostBuilder(b => b.UseSetting("Auth:RegistrationEnabled", registration.ToString())
            .ConfigureServices(services => services.AddSingleton<IGoogleVerifier>(new GoogleStub(email))));

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task RegistrationCreatesOneLeatherWalletAndDefaultCategoryOrder(bool viaGoogle)
    {
        var account = Credentials();
        await using var host = GoogleHost(account.Email);
        using var client = host.CreateClient(Options);
        var token = new { idToken = Guid.NewGuid().ToString() };
        var registration = viaGoogle
            ? await Post(client, "google", token, HttpStatusCode.OK)
            : await Register(client, account);
        var session = (await registration.Content.ReadFromJsonAsync<SessionResponse>())!;
        await using var db = api.OpenDatabase(session.UserId);
        var wallet = await db.Wallets.SingleAsync();
        Assert.Equal(session.UserId, wallet.OwnerId);
        Assert.Equal(7, wallet.Id.Version);
        Assert.Equal("Leather Wallet", wallet.Name);
        Assert.Equal("regular", wallet.Type);
        Assert.Equal("VND", wallet.Currency);
        Assert.Equal("basic.wallet", wallet.Icon);
        Assert.False(wallet.IsArchived);
        Assert.Empty(await db.Transactions.ToListAsync());

        var shared = await db.Categories.Where(row => row.OwnerId == null)
            .ToDictionaryAsync(row => row.Id, row => row.SystemKey!);
        var order = (await db.Users.AsNoTracking().SingleAsync(row => row.Id == session.UserId)).CategoryOrder!;
        Assert.Equal(shared.Count, order.Distinct().Count());
        var keys = order.Select(id => shared[id]).ToArray();
        Assert.Equal(
            ["expense.entertainment.food_and_drink", "expense.entertainment.coffee", "expense.entertainment.parking",
             "expense.entertainment.accommodation", "expense.entertainment.tickets", "expense.entertainment.vehicle_rental",
             "expense.entertainment.flights", "expense.entertainment.movies", "expense.entertainment.games"],
            keys.Where(key => key.StartsWith("expense.entertainment.", StringComparison.Ordinal)));
        Assert.Equal(
            ["income.salary", "income.side_work", "income.bonus", "income.gifts_received", "income.sales",
             "income.received_money", "income.deposit", "income.profit", "income.other"],
            keys.Where(key => key.StartsWith("income.", StringComparison.Ordinal)));

        if (!viaGoogle) await Post(client, "login", account, HttpStatusCode.OK);
        await Post(client, "google", token, HttpStatusCode.OK);
        Assert.Equal(wallet.Id, (await db.Wallets.SingleAsync()).Id);
        Assert.Equal(order, (await db.Users.AsNoTracking().SingleAsync(row => row.Id == session.UserId)).CategoryOrder);
    }

    [Fact]
    public async Task GoogleRequiresBothVerifiedAddressesAndNeverReplacesLinkedIdentity()
    {
        var account = Credentials();
        await using var host = GoogleHost(account.Email.ToUpperInvariant());
        using var client = host.CreateClient(Options);
        var token = new { idToken = Guid.NewGuid().ToString() };
        using var scope = host.Services.CreateScope();
        var users = scope.ServiceProvider.GetRequiredService<UserManager<OurMoney.Api.Data.User>>();
        var legacy = new OurMoney.Api.Data.User { UserName = account.Email, Email = account.Email, ClientUpdatedAt = DateTime.UtcNow };
        Assert.True((await users.CreateAsync(legacy, "old password")).Succeeded);
        await Post(client, "signup", new { account.Email });
        await Post(client, "google", token, HttpStatusCode.Conflict);
        await using var db = api.OpenDatabase();
        var id = legacy.Id;
        Assert.False(await db.UserLogins.IgnoreQueryFilters().AnyAsync(l => l.UserId == id));
        await api.Mail.ConfirmAsync(client, account.Email, account.Password);
        await Post(client, "login", new { account.Email, password = "old password" }, HttpStatusCode.Unauthorized);
        await Post(client, "google", new { idToken = "unverified" }, HttpStatusCode.Unauthorized);
        var login = await Post(client, "google", token, HttpStatusCode.OK);
        Assert.Equal(id, (await login.Content.ReadFromJsonAsync<SessionResponse>())!.UserId);
        await Post(client, "google", new { idToken = "other" }, HttpStatusCode.Conflict);
        await Post(client, "google", token, HttpStatusCode.OK);
        await Post(client, "login", account, HttpStatusCode.OK);
        await using var owned = api.OpenDatabase(id);
        Assert.Empty(await owned.Wallets.ToListAsync());
    }

    [Theory]
    [InlineData(false)]
    [InlineData(true)]
    public async Task GoogleReauthenticationCannotCreateOrLinkAnotherAccount(bool existingAddress)
    {
        var account = Credentials();
        var other = Credentials();
        await using var accountHost = GoogleHost(account.Email);
        await using var otherHost = GoogleHost(other.Email);
        using var client = accountHost.CreateClient(Options);
        using var otherClient = otherHost.CreateClient(Options);
        var subject = Guid.NewGuid().ToString();
        var created = await Post(client, "google", new { idToken = subject }, HttpStatusCode.OK);
        var original = (await created.Content.ReadFromJsonAsync<SessionResponse>())!;
        if (existingAddress) await Register(otherClient, other);

        var otherSubject = Guid.NewGuid().ToString();
        var refused = await Post(otherClient, "google/reauth",
            new { idToken = otherSubject, expectedUserId = original.UserId }, HttpStatusCode.Conflict);
        Assert.False(refused.Headers.Contains("Set-Cookie"));
        await using var db = api.OpenDatabase();
        Assert.Equal(existingAddress, await db.Users.AnyAsync(user => user.Email == other.Email));
        Assert.False(await db.UserLogins.IgnoreQueryFilters().AnyAsync(login => login.ProviderKey == otherSubject));

        var restored = await Post(client, "google/reauth",
            new { idToken = subject, expectedUserId = original.UserId }, HttpStatusCode.OK);
        Assert.Equal(original.UserId, (await restored.Content.ReadFromJsonAsync<SessionResponse>())!.UserId);
        Assert.NotEqual(Cookie(created), Cookie(restored));
        await Post(client, "google/reauth",
            new { idToken = "unverified", expectedUserId = original.UserId }, HttpStatusCode.Unauthorized);
        await Post(client, "google/reauth",
            new { idToken = subject, expectedUserId = Guid.CreateVersion7() }, HttpStatusCode.Conflict);
        await Post(client, "google/reauth",
            new { idToken = subject, expectedUserId = Guid.NewGuid() }, HttpStatusCode.BadRequest);
    }

    [Fact]
    public async Task SignupLinkCannotSetAPasswordAfterGoogleCreatesAnAccount()
    {
        var account = Credentials();
        await using var host = GoogleHost(account.Email);
        using var client = host.CreateClient(Options);
        await Post(client, "signup", new { account.Email });
        var token = api.Mail.SignupToken(account.Email);
        await Post(client, "google", new { idToken = Guid.NewGuid().ToString() }, HttpStatusCode.OK);
        await Post(client, "verify-email", new { token, account.Password }, HttpStatusCode.BadRequest);
        await Post(client, "login", account, HttpStatusCode.Unauthorized);
    }

    [Fact]
    public async Task RecoverySetsTheFirstPasswordForAnExistingGoogleAccount()
    {
        var account = Credentials();
        await using var host = GoogleHost(account.Email);
        using var client = host.CreateClient(Options);
        var google = new { idToken = Guid.NewGuid().ToString() };
        var signUp = await Post(client, "google", google, HttpStatusCode.OK);
        var original = (await signUp.Content.ReadFromJsonAsync<SessionResponse>())!;
        const string wallets = "/api/v1/wallets";
        client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", original.AccessToken);
        var wallet = Assert.Single((await client.GetFromJsonAsync<WalletResponse[]>(wallets))!);
        client.DefaultRequestHeaders.Authorization = null;
        await Post(client, "login", account, HttpStatusCode.Unauthorized);

        await Post(client, "forgot-password", new { account.Email });
        Assert.True(api.Mail.HasMailFor(account.Email), "Password recovery should send a link to the Google account's email.");
        Assert.StartsWith("/reset-password#", api.Mail.PathFor(account.Email));
        var link = api.Mail.Link(account.Email);
        Assert.Equal(original.UserId, link.UserId);
        var reset = new { link.UserId, link.Token, account.Password };
        await Post(client, "reset-password", reset);
        await Post(client, "reset-password", reset, HttpStatusCode.BadRequest);
        Assert.Equal(HttpStatusCode.Unauthorized, (await WithCookie(client, Cookie(signUp))).StatusCode);

        var passwordSignIn = await Post(client, "login", account, HttpStatusCode.OK);
        var googleSignIn = await Post(client, "google", google, HttpStatusCode.OK);
        foreach (var response in new[] { passwordSignIn, googleSignIn })
        {
            var session = (await response.Content.ReadFromJsonAsync<SessionResponse>())!;
            Assert.Equal(original.UserId, session.UserId);
            client.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", session.AccessToken);
            Assert.Equal(wallet, Assert.Single((await client.GetFromJsonAsync<WalletResponse[]>(wallets))!));
        }
    }

    [Fact]
    public async Task ThirdPartyGoogleAddressRequiresAdditionalProof()
    {
        var address = "example@other.example";
        await using var host = GoogleHost(address);
        using var client = host.CreateClient(Options);
        var token = new { idToken = "external" };
        await Post(client, "google", token, (HttpStatusCode)428);
        var emailProof = api.Mail.PathFor(address).Split('=')[1];
        await Post(client, "google", new { idToken = "different", emailProof }, HttpStatusCode.Unauthorized);
        await Post(client, "google", new { token.idToken, emailProof }, HttpStatusCode.OK);
        await Post(client, "google", token, HttpStatusCode.OK);
    }

    [Fact]
    public async Task RegistrationSwitchBlocksBothKindsOfRegistrationButAllowsReturningUsers()
    {
        var address = Credentials().Email;
        await using var disabled = GoogleHost(address, false);
        using var client = disabled.CreateClient(Options);
        var account = Credentials();
        var google = new { idToken = "registration" };
        await Post(client, "signup", new { account.Email }, HttpStatusCode.Forbidden);
        await Post(client, "google", google, HttpStatusCode.Forbidden);
        await using var enabled = GoogleHost(address);
        using var open = enabled.CreateClient(Options);
        await Post(open, "signup", new { account.Email });
        var token = api.Mail.SignupToken(account.Email);
        await Post(client, "verify-email/preview", new { token }, HttpStatusCode.Forbidden);
        await Post(client, "verify-email", new { token, account.Password }, HttpStatusCode.Forbidden);
        await Register(open, account);
        await Post(open, "google", google, HttpStatusCode.OK);
        await Post(client, "google", google, HttpStatusCode.OK);
        await Post(client, "login", account, HttpStatusCode.OK);
    }

    [Fact]
    public async Task InvalidGoogleTokenIsRejectedAndRateLimited()
    {
        await using var host = api.Factory.WithWebHostBuilder(b => b.UseSetting("Auth:RequestsPerMinute", "1"));
        using var client = host.CreateClient(Options);
        var invalid = new { idToken = "invalid" };
        await Post(client, "google", invalid, HttpStatusCode.Unauthorized);
        await Post(client, "google", invalid, HttpStatusCode.TooManyRequests);
    }
}
