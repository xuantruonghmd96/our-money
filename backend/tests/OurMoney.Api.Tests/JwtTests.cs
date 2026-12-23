using System.Security.Claims;
using System.Security.Cryptography;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;
using OurMoney.Api.Auth;
using Xunit;

namespace OurMoney.Api.Tests;

public class JwtTests
{
    private static WebApplicationFactory<Program> Host(string key, string minutes = "12", string previous = "") =>
        new WebApplicationFactory<Program>().WithWebHostBuilder(b => b
            .UseEnvironment("Testing")
            .UseSetting("ConnectionStrings:OurMoney", "")
            .UseSetting("Auth:AccessTokenMinutes", minutes)
            .UseSetting("Auth:JwtPrivateKey", key)
            .UseSetting("Auth:JwtPreviousPublicKey", previous));

    private static async Task<AuthenticateResult> Authenticate(WebApplicationFactory<Program> host, string token)
    {
        using var scope = host.Services.CreateScope();
        var context = new DefaultHttpContext { RequestServices = scope.ServiceProvider };
        context.Request.Headers.Authorization = $"Bearer {token}";
        return await context.AuthenticateAsync();
    }

    [Fact]
    public async Task SignedJwtUsesConfiguredLifetimeAndAuthenticatesWithoutDatabase()
    {
        await using var host = Host(ApiFixture.NewSigningKey());
        var service = host.Services.GetRequiredService<JwtTokenService>();
        var user = Guid.NewGuid();
        var session = Guid.NewGuid();
        var token = service.Issue(user, session);
        var jwt = new JsonWebToken(token);
        Assert.Equal("ES256", jwt.Alg);
        Assert.NotEmpty(jwt.Kid);
        Assert.NotEmpty(jwt.Id);
        Assert.Equal(user.ToString(), jwt.Subject);
        Assert.Equal(session.ToString(), jwt.GetClaim("session_id").Value);
        Assert.Equal(TimeSpan.FromMinutes(12), jwt.ValidTo - jwt.IssuedAt);
        Assert.Equal(720, service.LifetimeSeconds);
        var result = await Authenticate(host, token);
        Assert.Equal(user.ToString(), result.Principal?.FindFirstValue(ClaimTypes.NameIdentifier));
    }

    [Fact]
    public async Task RotationAcceptsOldJwtOnlyWhilePreviousPublicKeyIsConfigured()
    {
        using var old = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        await using var first = Host(Convert.ToBase64String(old.ExportPkcs8PrivateKey()));
        var token = first.Services.GetRequiredService<JwtTokenService>().Issue(Guid.NewGuid(), Guid.NewGuid());
        var next = ApiFixture.NewSigningKey();
        await using var overlap = Host(next, previous: Convert.ToBase64String(old.ExportSubjectPublicKeyInfo()));
        Assert.True((await Authenticate(overlap, token)).Succeeded);
        await using var rotated = Host(next);
        Assert.False((await Authenticate(rotated, token)).Succeeded);
    }

    [Theory]
    [InlineData("other", "our-money-api", true)]
    [InlineData("our-money", "other", true)]
    [InlineData("our-money", "our-money-api", false)]
    public async Task RejectsWrongIssuerAudienceOrSignature(string issuer, string audience, bool matchingKey)
    {
        using var key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        await using var host = Host(Convert.ToBase64String(key.ExportPkcs8PrivateKey()));
        var service = host.Services.GetRequiredService<JwtTokenService>();
        var user = Guid.NewGuid();
        var kid = new JsonWebToken(service.Issue(user, Guid.NewGuid())).Kid;
        using var other = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        var signing = new ECDsaSecurityKey(matchingKey ? key : other) { KeyId = kid };
        var token = new JsonWebTokenHandler().CreateToken(new SecurityTokenDescriptor
        {
            Issuer = issuer,
            Audience = audience,
            Claims = new Dictionary<string, object> { ["sub"] = user.ToString() },
            SigningCredentials = new SigningCredentials(signing, SecurityAlgorithms.EcdsaSha256)
        });
        Assert.False((await Authenticate(host, token)).Succeeded);
    }

    [Fact]
    public async Task MissingSigningKeyAndNonpositiveLifetimeFailAtStartup()
    {
        await using var missing = Host("");
        Assert.Throws<InvalidOperationException>(() => missing.CreateClient());
        await using var invalid = Host(ApiFixture.NewSigningKey(), "0");
        Assert.Throws<InvalidOperationException>(() => invalid.CreateClient());
    }
}
