using System.Security.Claims;
using System.Xml.Linq;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Storage;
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
        if (db.Database.GetMigrations().Any())
        {
            await db.Database.MigrateAsync();
        }
        else
        {
            await CreateTestSchemaAsync(db);
        }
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

    // Only for a fresh disposable test database while the app has no migrations.
    // Install triggers before the EF initialization hooks insert the shared categories.
    private static async Task CreateTestSchemaAsync(MoneyDbContext db)
    {
        var creator = db.GetService<IRelationalDatabaseCreator>();
        if (!await creator.ExistsAsync())
        {
            await creator.CreateAsync();
        }
        await creator.CreateTablesAsync();
        await db.Database.ExecuteSqlRawAsync("""
            CREATE FUNCTION set_updated_at() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
                NEW.updated_at := clock_timestamp();
                RETURN NEW;
            END;
            $$;
            CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON users
                FOR EACH ROW EXECUTE FUNCTION set_updated_at();
            CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON wallets
                FOR EACH ROW EXECUTE FUNCTION set_updated_at();
            CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON categories
                FOR EACH ROW EXECUTE FUNCTION set_updated_at();
            CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON transactions
                FOR EACH ROW EXECUTE FUNCTION set_updated_at();

            CREATE FUNCTION protect_category_ownership() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
                IF OLD.owner_id IS NULL OR (TG_OP = 'UPDATE' AND NEW.owner_id IS DISTINCT FROM OLD.owner_id) THEN
                    RAISE EXCEPTION 'System categories and category ownership are locked' USING ERRCODE = '23514';
                END IF;
                IF TG_OP = 'DELETE' THEN RETURN OLD; END IF;
                RETURN NEW;
            END;
            $$;
            CREATE TRIGGER protect_category_ownership BEFORE UPDATE OR DELETE ON categories
                FOR EACH ROW EXECUTE FUNCTION protect_category_ownership();

            CREATE FUNCTION check_transaction_category() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
                IF NOT EXISTS (
                    SELECT FROM categories WHERE id = NEW.category_id
                        AND (owner_id IS NULL OR owner_id = NEW.owner_id)
                ) THEN
                    RAISE EXCEPTION 'Invalid transaction category' USING ERRCODE = '23503';
                END IF;
                RETURN NEW;
            END;
            $$;
            CREATE TRIGGER check_transaction_category BEFORE INSERT OR UPDATE OF category_id, owner_id ON transactions
                FOR EACH ROW EXECUTE FUNCTION check_transaction_category();

            -- Live transactions require a live category. Deleted transactions keep only the original ID reference.
            ALTER TABLE categories ADD UNIQUE (id, is_deleted);
            ALTER TABLE transactions
                ADD COLUMN required_category_is_deleted boolean
                    GENERATED ALWAYS AS (CASE WHEN NOT is_deleted THEN false END) STORED,
                ADD CONSTRAINT fk_transactions_live_category FOREIGN KEY (category_id, required_category_is_deleted)
                    REFERENCES categories (id, is_deleted);
            """);
        await db.Database.EnsureCreatedAsync();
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
