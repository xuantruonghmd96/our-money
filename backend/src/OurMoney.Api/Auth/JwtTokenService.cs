using System.Security.Claims;
using System.Security.Cryptography;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.JsonWebTokens;
using Microsoft.IdentityModel.Tokens;

namespace OurMoney.Api.Auth;

public sealed class JwtTokenService : IDisposable
{
    private const string Issuer = "our-money";
    private const string Audience = "our-money-api";
    private readonly TimeProvider clock;
    private readonly SigningCredentials signing;
    private readonly List<ECDsaSecurityKey> keys = [];
    private readonly JsonWebTokenHandler handler = new();
    public int LifetimeSeconds { get; }

    public JwtTokenService(IConfiguration config, TimeProvider clock)
    {
        this.clock = clock;
        var minutes = config.GetValue("Auth:AccessTokenMinutes", 30);
        if (minutes <= 0 || minutes > int.MaxValue / 60)
            throw new InvalidOperationException("Auth:AccessTokenMinutes must be a positive lifetime in minutes.");
        LifetimeSeconds = minutes * 60;

        var privateKey = config["Auth:JwtPrivateKey"];
        if (string.IsNullOrWhiteSpace(privateKey))
            throw new InvalidOperationException("Set Auth:JwtPrivateKey to a base64 PKCS#8 P-256 private key.");
        var active = LoadKey(privateKey, true);
        keys.Add(active);
        signing = new SigningCredentials(active, SecurityAlgorithms.EcdsaSha256);
        if (config["Auth:JwtPreviousPublicKey"] is { Length: > 0 } previous)
            keys.Add(LoadKey(previous, false));
    }

    private static ECDsaSecurityKey LoadKey(string encoded, bool signing)
    {
        var ec = ECDsa.Create();
        try
        {
            var bytes = Convert.FromBase64String(encoded);
            int read;
            if (signing) ec.ImportPkcs8PrivateKey(bytes, out read);
            else ec.ImportSubjectPublicKeyInfo(bytes, out read);
            if (read != bytes.Length || ec.ExportParameters(false).Curve.Oid.Value != ECCurve.NamedCurves.nistP256.Oid.Value)
                throw new InvalidOperationException("JWT keys must use the P-256 curve.");
            var id = Base64UrlEncoder.Encode(SHA256.HashData(ec.ExportSubjectPublicKeyInfo()));
            return new ECDsaSecurityKey(ec) { KeyId = id };
        }
        catch
        {
            ec.Dispose();
            throw;
        }
    }

    public string Issue(Guid userId, Guid sessionId)
    {
        var now = clock.GetUtcNow().UtcDateTime;
        return handler.CreateToken(new SecurityTokenDescriptor
        {
            Issuer = Issuer,
            Audience = Audience,
            IssuedAt = now,
            NotBefore = now,
            Expires = now.AddSeconds(LifetimeSeconds),
            SigningCredentials = signing,
            Claims = new Dictionary<string, object>
            {
                [JwtRegisteredClaimNames.Sub] = userId.ToString(),
                [JwtRegisteredClaimNames.Jti] = Guid.NewGuid().ToString(),
                ["session_id"] = sessionId.ToString()
            }
        });
    }

    public void Configure(JwtBearerOptions options)
    {
        // Map sub to the NameIdentifier claim consumed by MoneyDbContext.
        options.MapInboundClaims = true;
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidIssuer = Issuer,
            ValidAudience = Audience,
            IgnoreTrailingSlashWhenValidatingAudience = false,
            ValidAlgorithms = [SecurityAlgorithms.EcdsaSha256],
            IssuerSigningKeys = keys,
            TryAllIssuerSigningKeys = false,
            ValidateIssuerSigningKey = true,
            ValidateIssuer = true,
            ValidateAudience = true,
            ValidateLifetime = true,
            RequireExpirationTime = true,
            ClockSkew = TimeSpan.FromSeconds(30)
        };
        options.Events.OnTokenValidated = context =>
        {
            if (!Guid.TryParse(context.Principal?.FindFirstValue(ClaimTypes.NameIdentifier), out var owner)
                || owner == Guid.Empty)
                context.Fail("Missing or invalid account ID.");
            return Task.CompletedTask;
        };
    }

    public void Dispose()
    {
        foreach (var key in keys) key.ECDsa.Dispose();
    }
}
