using System.Security.Claims;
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

public sealed class ApiFixture : IAsyncLifetime
{
    private PostgreSqlContainer? container;
    private string connectionString = null!;
    public WebApplicationFactory<Program> Factory { get; private set; } = null!;
    public TestClock Clock { get; } = new();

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
            builder.UseSetting("ConnectionStrings:OurMoney", connectionString);
            builder.ConfigureServices(services => services.AddSingleton<TimeProvider>(Clock));
        });
        await using var db = OpenDatabase();
        await db.Database.MigrateAsync();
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
