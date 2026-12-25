using System.Collections.Concurrent;
using System.Net.Http.Json;
using Microsoft.AspNetCore.WebUtilities;
using OurMoney.Api.Auth;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Xml.Linq;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Npgsql;
using OurMoney.Api.Data;
using Testcontainers.PostgreSql;
using Xunit;

namespace OurMoney.Api.Tests;

public class ApiFixture : IAsyncLifetime
{
    private PostgreSqlContainer? container;
    private string connectionString = null!;
    public WebApplicationFactory<Program> Factory { get; private set; } = null!;
    public TestMailbox Mail { get; } = new();
    public TestClock Clock { get; } = new();
    protected virtual string? TargetMigration => null;

    internal static string NewSigningKey()
    {
        using var key = ECDsa.Create(ECCurve.NamedCurves.nistP256);
        return Convert.ToBase64String(key.ExportPkcs8PrivateKey());
    }

    public async Task InitializeAsync()
    {
        var local = GetLocalPostgres();
        if (string.IsNullOrWhiteSpace(local))
        {
            container = new PostgreSqlBuilder("postgres:18.6").Build();
            await container.StartAsync();
            connectionString = container.GetConnectionString();
        }
        else
        {
            // Use the local server only. Never migrate or drop the caller's database.
            connectionString = new NpgsqlConnectionStringBuilder(local)
            {
                Database = $"our_money_test_{Guid.NewGuid():N}",
                Pooling = false
            }.ConnectionString;
        }

        Factory = new WebApplicationFactory<Program>().WithWebHostBuilder(builder =>
        {
            builder.UseEnvironment("Testing");
            builder.UseSetting("Auth:JwtPrivateKey", NewSigningKey());
            builder.UseSetting("Auth:AccessTokenMinutes", "30");
            builder.UseSetting("ConnectionStrings:OurMoney", connectionString);
            builder.UseSetting("Auth:RequestsPerMinute", "1000");
            builder.UseSetting("Auth:GoogleClientId", "test.apps.googleusercontent.com");
            builder.ConfigureServices(services => services.AddSingleton<TimeProvider>(Clock).AddSingleton<IAuthEmail>(Mail));
        });
        await using var db = OpenDatabase();
        await db.Database.MigrateAsync(TargetMigration);
    }

    private static string? GetLocalPostgres()
    {
        const string key = "OUR_MONEY_TEST_POSTGRES";
        var connection = Environment.GetEnvironmentVariable(key);
        if (!string.IsNullOrWhiteSpace(connection))
        {
            return connection;
        }

        // Direct assembly runners can skip the project's VSTest settings.
        var path = Path.Combine(AppContext.BaseDirectory, ".env.runsettings");
        if (!File.Exists(path))
        {
            return null;
        }

        return XElement.Load(path)
            .Element("RunConfiguration")?.Element("EnvironmentVariables")?.Element(key)?.Value;
    }

    public MoneyDbContext OpenDatabase(Guid? owner = null)
    {
        var options = new DbContextOptionsBuilder<MoneyDbContext>()
            .UseNpgsql(connectionString, postgres => postgres.SetPostgresVersion(18, 0)).Options;
        var accessor = new TestAccessor();
        if (owner is Guid id)
        {
            accessor.HttpContext = new DefaultHttpContext
            {
                User = new ClaimsPrincipal(new ClaimsIdentity(
                    [new Claim(ClaimTypes.NameIdentifier, id.ToString())], "test"))
            };
        }
        return new MoneyDbContext(options, accessor);
    }

    public async Task DisposeAsync()
    {
        if (Factory is not null)
        {
            await Factory.DisposeAsync();
        }
        if (container is not null)
        {
            await container.DisposeAsync();
        }
        else if (connectionString is not null)
        {
            await using var db = OpenDatabase();
            await db.Database.EnsureDeletedAsync();
        }
    }

    private sealed class TestAccessor : IHttpContextAccessor
    {
        public HttpContext? HttpContext { get; set; }
    }
}

public sealed class TestClock : TimeProvider
{
    public DateTimeOffset Now { get; set; } = DateTimeOffset.UtcNow;
    public override DateTimeOffset GetUtcNow() => Now;
}

public sealed class TestMailbox : IAuthEmail
{
    private readonly ConcurrentDictionary<string, string> links = new(StringComparer.OrdinalIgnoreCase);

    public Task SendAsync(string address, string subject, string path, CancellationToken ct)
    {
        links[address] = path;
        return Task.CompletedTask;
    }

    public bool HasMailFor(string address) => links.ContainsKey(address);

    public string PathFor(string address) => links[address];

    public string SignupToken(string address) => QueryHelpers.ParseQuery(PathFor(address).Split('#')[1])["token"].ToString();

    public LinkRequest Link(string address)
    {
        var fields = QueryHelpers.ParseQuery(PathFor(address).Split('#')[1]);
        return new LinkRequest { UserId = Guid.Parse(fields["userId"].ToString()), Token = fields["token"].ToString() };
    }

    public async Task ConfirmAsync(HttpClient client, string address, string password)
    {
        using var confirmed = await client.PostAsJsonAsync("/api/v1/auth/verify-email", new { token = SignupToken(address), password });
        confirmed.EnsureSuccessStatusCode();
    }
}
