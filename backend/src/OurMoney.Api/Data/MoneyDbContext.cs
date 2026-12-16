using System.Security.Claims;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace OurMoney.Api.Data;

public sealed partial class MoneyDbContext(DbContextOptions<MoneyDbContext> options, IHttpContextAccessor http)
    : IdentityUserContext<User, Guid>(options)
{
    public DbSet<Wallet> Wallets => Set<Wallet>();
    public DbSet<Category> Categories => Set<Category>();
    public DbSet<Transaction> Transactions => Set<Transaction>();

    private Guid? CurrentOwnerId =>
        http.HttpContext?.User is { Identity.IsAuthenticated: true } user &&
        Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : null;

    protected override void OnConfiguring(DbContextOptionsBuilder options) =>
        options.UseSeeding(SystemCategories.Seed).UseAsyncSeeding(SystemCategories.SeedAsync);

    // Identity needs an exact match before authentication. Never disable the live-row filter.
    internal IQueryable<User> LoginByEmail(string normalizedEmail) =>
        Users.IgnoreQueryFilters(["Owner"]).Where(u => u.NormalizedEmail == normalizedEmail);

    protected override void OnModelCreating(ModelBuilder model)
    {
        base.OnModelCreating(model);
        var users = ConfigureOwnedRow<User>(model, "users");
        users.ToTable(t => t.HasCheckConstraint("ck_users_self_owned", "owner_id = id"));
        users.Property(u => u.Id).UsePropertyAccessMode(PropertyAccessMode.Property);
        users.Property(u => u.Email).HasColumnName("email").HasMaxLength(254).IsRequired();
        users.Property(u => u.NormalizedEmail).HasColumnName("normalized_email").HasMaxLength(254).IsRequired();
        users.Property(u => u.UserName).HasColumnName("user_name").HasMaxLength(254).IsRequired();
        users.Property(u => u.NormalizedUserName).HasColumnName("normalized_user_name").HasMaxLength(254).IsRequired();
        users.Property(u => u.PasswordHash).HasColumnName("password_hash").IsRequired();
        users.Property(u => u.SecurityStamp).HasColumnName("security_stamp");
        users.Property(u => u.ConcurrencyStamp).HasColumnName("concurrency_stamp");
        users.Property(u => u.EmailConfirmed).HasColumnName("email_confirmed");
        users.Property(u => u.PhoneNumber).HasColumnName("phone_number");
        users.Property(u => u.PhoneNumberConfirmed).HasColumnName("phone_number_confirmed");
        users.Property(u => u.TwoFactorEnabled).HasColumnName("two_factor_enabled");
        users.Property(u => u.LockoutEnd).HasColumnName("lockout_end");
        users.Property(u => u.LockoutEnabled).HasColumnName("lockout_enabled");
        users.Property(u => u.AccessFailedCount).HasColumnName("access_failed_count");
        users.Property(u => u.IsDeleted).IsConcurrencyToken();
        users.HasIndex(u => u.NormalizedEmail).IsUnique().HasDatabaseName("ux_users_normalized_email");
        users.HasIndex(u => u.NormalizedUserName).IsUnique().HasDatabaseName("ux_users_normalized_user_name");

        model.Entity<IdentityUserClaim<Guid>>().HasQueryFilter(c => c.UserId == CurrentOwnerId);
        model.Entity<IdentityUserLogin<Guid>>().HasQueryFilter(l => l.UserId == CurrentOwnerId);
        model.Entity<IdentityUserToken<Guid>>().HasQueryFilter(t => t.UserId == CurrentOwnerId);

        var wallets = ConfigureOwnedRow<Wallet>(model, "wallets");
        wallets.Property(w => w.Name).HasColumnName("name");
        wallets.Property(w => w.Type).HasColumnName("type");
        wallets.Property(w => w.Currency).HasColumnName("currency").HasMaxLength(3);
        wallets.ToTable(t =>
        {
            t.HasCheckConstraint("ck_wallets_type", "type = 'regular'");
            t.HasCheckConstraint("ck_wallets_currency", "currency ~ '^[A-Z]{3}$'");
        });

        var categories = ConfigureOwnedRow<Category>(model, "categories", allowSystemRows: true);
        categories.Property(c => c.Type).HasColumnName("type");
        categories.Property(c => c.Name).HasColumnName("name");
        categories.Property(c => c.SystemKey).HasColumnName("system_key");
        categories.HasIndex(c => c.SystemKey).IsUnique().HasFilter("system_key IS NOT NULL");
        categories.ToTable(t =>
        {
            t.HasCheckConstraint("ck_categories_type", "type IN ('income', 'expense')");
            t.HasCheckConstraint("ck_categories_label",
                "(owner_id IS NOT NULL AND system_key IS NULL AND name IS NOT NULL AND btrim(name) <> '') OR " +
                "(owner_id IS NULL AND system_key IS NOT NULL AND btrim(system_key) <> '' AND name IS NULL AND NOT is_deleted)");
        });

        var transactions = ConfigureOwnedRow<Transaction>(model, "transactions");
        transactions.Property(x => x.WalletId).HasColumnName("wallet_id");
        transactions.Property(x => x.CategoryId).HasColumnName("category_id");
        transactions.Property(x => x.AmountMinor).HasColumnName("amount_minor");
        transactions.Property(x => x.OccurredAt).HasColumnName("occurred_at");
        transactions.Property(x => x.LocalDate).HasColumnName("local_date");
        transactions.Property(x => x.Note).HasColumnName("note");
        transactions.Property(x => x.IncludeInReports).HasColumnName("include_in_reports");
        transactions.Property(x => x.CreatedBy).HasColumnName("created_by");
        transactions.Property(x => x.LastEditedBy).HasColumnName("last_edited_by");
        transactions.ToTable(t => t.HasCheckConstraint("ck_transactions_amount", "amount_minor > 0"));
        transactions.HasIndex(x => new { x.OwnerId, x.LocalDate });
        transactions.HasQueryFilter("VisibleWallet", x => !x.Wallet.IsDeleted);

        // Wallets always belong to the transaction owner. A category can also be global.
        transactions.HasOne(x => x.Wallet).WithMany()
            .HasForeignKey(x => new { x.OwnerId, x.WalletId })
            .HasPrincipalKey(w => new { w.OwnerId, w.Id }).OnDelete(DeleteBehavior.Restrict);
        transactions.HasOne(x => x.Category).WithMany()
            .HasForeignKey(x => x.CategoryId).OnDelete(DeleteBehavior.Restrict);
        transactions.HasOne<User>().WithMany().HasForeignKey(x => x.CreatedBy).OnDelete(DeleteBehavior.Restrict);
        transactions.HasOne<User>().WithMany().HasForeignKey(x => x.LastEditedBy).OnDelete(DeleteBehavior.Restrict);
    }

    private EntityTypeBuilder<T> ConfigureOwnedRow<T>(ModelBuilder model, string table, bool allowSystemRows = false)
        where T : class, IOwnedRow
    {
        var row = model.Entity<T>();
        row.ToTable(table, t => t.HasCheckConstraint($"ck_{table}_uuidv7", "coalesce(uuid_extract_version(id), 0) = 7"));
        row.Property(x => x.Id).HasColumnName("id").ValueGeneratedOnAdd();
        row.Property(x => x.OwnerId).HasColumnName("owner_id")
            .IsRequired(!allowSystemRows).IsConcurrencyToken(allowSystemRows);
        row.Property(x => x.ClientUpdatedAt).HasColumnName("client_updated_at");
        row.Property(x => x.UpdatedAt).HasColumnName("updated_at").ValueGeneratedOnAddOrUpdate();
        row.Property(x => x.IsDeleted).HasColumnName("is_deleted");
        row.HasIndex(x => x.UpdatedAt);
        row.HasQueryFilter("Live", x => !x.IsDeleted);
        row.HasQueryFilter("Owner", x =>
            CurrentOwnerId != null && (x.OwnerId == CurrentOwnerId || (allowSystemRows && x.OwnerId == null)));
        if (typeof(T) != typeof(User))
        {
            row.HasOne<User>().WithMany().HasForeignKey(x => x.OwnerId).OnDelete(DeleteBehavior.Restrict);
        }
        return row;
    }
}
