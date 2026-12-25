using System.Security.Claims;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace OurMoney.Api.Data;

public sealed partial class MoneyDbContext(DbContextOptions<MoneyDbContext> options, IHttpContextAccessor http)
    : IdentityUserContext<User, Guid>(options)
{
    public DbSet<RefreshSession> RefreshSessions => Set<RefreshSession>();
    public DbSet<UserIconPack> UserIconPacks => Set<UserIconPack>();
    public DbSet<Wallet> Wallets => Set<Wallet>();
    public DbSet<Category> Categories => Set<Category>();
    public DbSet<UserCategorySetting> UserCategorySettings => Set<UserCategorySetting>();
    public DbSet<CategoryWallet> CategoryWallets => Set<CategoryWallet>();
    public DbSet<Event> Events => Set<Event>();
    public DbSet<Participant> Participants => Set<Participant>();
    public DbSet<Transaction> Transactions => Set<Transaction>();
    internal DbSet<SyncPushRequest> SyncPushRequests => Set<SyncPushRequest>();
    internal DbSet<SyncPushCheckpoint> SyncPushResults => Set<SyncPushCheckpoint>();

    internal Guid OwnerId => CurrentOwnerId ?? throw new InvalidOperationException("An authenticated account is required.");

    private Guid? CurrentOwnerId =>
        http.HttpContext?.User is { Identity.IsAuthenticated: true } user &&
        Guid.TryParse(user.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : null;

    protected override void OnConfiguring(DbContextOptionsBuilder options) =>
        options.UseSeeding(SystemCategories.Seed).UseAsyncSeeding(SystemCategories.SeedAsync);

    protected override void OnModelCreating(ModelBuilder model)
    {
        base.OnModelCreating(model);
        ConfigureSyncPush(model);

        // Identity can look up any live account. Scope profile queries to the authenticated user's ID.
        var users = ConfigureBaseRow<User>(model, "users");
        users.Property(u => u.BaseCurrency).HasColumnName("base_currency").HasMaxLength(3).HasDefaultValue("VND");
        users.Property(u => u.WeekStartsOn).HasColumnName("week_starts_on")
            .HasDefaultValue(DayOfWeek.Monday).HasSentinel(DayOfWeek.Monday);
        users.Property(u => u.Language).HasColumnName("language").HasDefaultValue("en");
        users.Property(u => u.CategoryOrder).HasColumnName("category_order");
        users.ToTable(t =>
        {
            t.HasCheckConstraint("ck_users_base_currency", "base_currency ~ '^[A-Z]{3}$'");
            t.HasCheckConstraint("ck_users_week_starts_on", "week_starts_on BETWEEN 0 AND 6");
            t.HasCheckConstraint("ck_users_language", "language IN ('en', 'vi')");
        });
        users.Property(u => u.Email).HasColumnName("email").HasMaxLength(254).IsRequired();
        users.Property(u => u.NormalizedEmail).HasColumnName("normalized_email").HasMaxLength(254).IsRequired();
        users.Property(u => u.UserName).HasColumnName("user_name").HasMaxLength(254).IsRequired();
        users.Property(u => u.NormalizedUserName).HasColumnName("normalized_user_name").HasMaxLength(254).IsRequired();
        users.Property(u => u.PasswordHash).HasColumnName("password_hash");
        users.Property(u => u.SecurityStamp).HasColumnName("security_stamp");
        users.Property(u => u.ConcurrencyStamp).HasColumnName("concurrency_stamp");
        users.Property(u => u.EmailConfirmed).HasColumnName("email_confirmed");
        users.Property(u => u.PhoneNumber).HasColumnName("phone_number");
        users.Property(u => u.PhoneNumberConfirmed).HasColumnName("phone_number_confirmed");
        users.Property(u => u.TwoFactorEnabled).HasColumnName("two_factor_enabled");
        users.Property(u => u.LockoutEnd).HasColumnName("lockout_end");
        users.Property(u => u.LockoutEnabled).HasColumnName("lockout_enabled");
        users.Property(u => u.AccessFailedCount).HasColumnName("access_failed_count");
        users.HasIndex(u => u.NormalizedEmail).IsUnique().HasDatabaseName("ux_users_normalized_email");
        users.HasIndex(u => u.NormalizedUserName).IsUnique().HasDatabaseName("ux_users_normalized_user_name");

        model.Entity<IdentityUserClaim<Guid>>().HasQueryFilter(c => c.UserId == CurrentOwnerId);
        model.Entity<IdentityUserLogin<Guid>>().HasQueryFilter(l => l.UserId == CurrentOwnerId);
        model.Entity<IdentityUserToken<Guid>>().HasQueryFilter(t => t.UserId == CurrentOwnerId);

        var sessions = model.Entity<RefreshSession>();
        sessions.ToTable("refresh_sessions");
        sessions.Property(s => s.Id).HasColumnName("id");
        sessions.Property(s => s.UserId).HasColumnName("user_id");
        sessions.Property(s => s.SecurityStamp).HasColumnName("security_stamp");
        sessions.Property(s => s.TokenHash).HasColumnName("token_hash").IsConcurrencyToken();
        sessions.Property(s => s.ExpiresAt).HasColumnName("expires_at");
        sessions.Property(s => s.RevokedAt).HasColumnName("revoked_at").IsConcurrencyToken();
        sessions.HasIndex(s => s.TokenHash).IsUnique();
        sessions.HasIndex(s => s.ExpiresAt);
        sessions.HasIndex(s => s.RevokedAt).HasFilter("revoked_at IS NOT NULL");
        sessions.HasOne<User>().WithMany().HasForeignKey(s => s.UserId);

        var packs = model.Entity<UserIconPack>();
        packs.ToTable("user_icon_packs", t => t.HasCheckConstraint("ck_user_icon_packs_source",
            "grant_source IN ('manual', 'purchase')"));
        packs.HasKey(p => new { p.UserId, p.PackKey });
        packs.Property(p => p.UserId).HasColumnName("user_id");
        packs.Property(p => p.PackKey).HasColumnName("pack_key");
        packs.Property(p => p.GrantedAt).HasColumnName("granted_at");
        packs.Property(p => p.GrantSource).HasColumnName("grant_source");
        packs.Property(p => p.RevokedAt).HasColumnName("revoked_at");
        packs.HasOne<User>().WithMany().HasForeignKey(p => p.UserId);
        packs.HasQueryFilter("Owner", p => p.UserId == CurrentOwnerId);

        var wallets = ConfigureOwnedRow<Wallet>(model, "wallets");
        wallets.Property(w => w.Name).HasColumnName("name");
        wallets.Property(w => w.Type).HasColumnName("type");
        wallets.Property(w => w.Currency).HasColumnName("currency").HasMaxLength(3);
        wallets.Property(w => w.Icon).HasColumnName("icon");
        wallets.Property(w => w.CreditLimitMinor).HasColumnName("credit_limit_minor");
        wallets.Property(w => w.IsArchived).HasColumnName("is_archived").HasDefaultValue(false);
        wallets.Property(w => w.ExcludeFromTotal).HasColumnName("exclude_from_total").HasDefaultValue(false);
        wallets.ToTable(t =>
        {
            t.HasCheckConstraint("ck_wallets_type", "type IN ('regular', 'credit')");
            t.HasCheckConstraint("ck_wallets_credit_limit",
                "credit_limit_minor IS NULL OR (type = 'credit' AND credit_limit_minor >= 0)");
            t.HasCheckConstraint("ck_wallets_currency", "currency ~ '^[A-Z]{3}$'");
        });

        var categories = ConfigureOwnedRow<Category>(model, "categories", allowSystemRows: true);
        categories.Property(c => c.Type).HasColumnName("type");
        categories.Property(c => c.Name).HasColumnName("name");
        categories.Property(c => c.SystemKey).HasColumnName("system_key");
        categories.Property(c => c.Icon).HasColumnName("icon");
        categories.Property(c => c.ParentId).HasColumnName("parent_id");
        categories.Property(c => c.AppliesToAllWallets).HasColumnName("applies_to_all_wallets").HasDefaultValue(true);
        categories.Property(c => c.DebtDirection).HasColumnName("debt_direction");
        categories.HasOne<Category>().WithMany().HasForeignKey(c => c.ParentId).OnDelete(DeleteBehavior.Restrict);
        categories.HasIndex(c => c.SystemKey).IsUnique().HasFilter("system_key IS NOT NULL");
        categories.ToTable(t =>
        {
            t.HasCheckConstraint("ck_categories_type", """
                (type IN ('income', 'expense') AND debt_direction IS NULL) OR
                (type = 'debt' AND owner_id IS NULL AND debt_direction IS NOT NULL AND (
                    (system_key IN ('debt.lend', 'debt.repay') AND debt_direction = 'outflow') OR
                    (system_key IN ('debt.collect', 'debt.borrow') AND debt_direction = 'inflow')))
                """);
            t.HasCheckConstraint("ck_categories_system_scope",
                "owner_id IS NOT NULL OR (applies_to_all_wallets AND (parent_id IS NULL OR type IN ('income', 'expense')))");
            t.HasCheckConstraint("ck_categories_label",
                "(owner_id IS NOT NULL AND system_key IS NULL AND name IS NOT NULL AND btrim(name) <> '') OR " +
                "(owner_id IS NULL AND system_key IS NOT NULL AND btrim(system_key) <> '' AND name IS NULL AND NOT is_deleted)");
        });

        var settings = ConfigureOwnedRow<UserCategorySetting>(model, "user_category_settings");
        settings.Property(s => s.CategoryId).HasColumnName("category_id");
        settings.Property(s => s.HiddenFromCreation).HasColumnName("hidden_from_creation");
        settings.Property(s => s.RestrictSystemWallets).HasColumnName("restrict_system_wallets");
        settings.HasIndex(s => new { s.OwnerId, s.CategoryId }).IsUnique().HasFilter("NOT is_deleted");
        settings.HasOne<Category>().WithMany().HasForeignKey(s => s.CategoryId).OnDelete(DeleteBehavior.Restrict);

        var assignments = ConfigureOwnedRow<CategoryWallet>(model, "category_wallets");
        assignments.Property(a => a.CategoryId).HasColumnName("category_id");
        assignments.Property(a => a.WalletId).HasColumnName("wallet_id");
        assignments.HasIndex(a => new { a.CategoryId, a.WalletId }).IsUnique().HasFilter("NOT is_deleted");
        assignments.HasOne<Category>().WithMany().HasForeignKey(a => a.CategoryId).OnDelete(DeleteBehavior.Restrict);
        assignments.HasOne<Wallet>().WithMany().HasForeignKey(a => new { a.OwnerId, a.WalletId })
            .HasPrincipalKey(w => new { w.OwnerId, w.Id }).OnDelete(DeleteBehavior.Restrict);

        var events = ConfigureOwnedRow<Event>(model, "events");
        events.Property(e => e.Name).HasColumnName("name");
        events.Property(e => e.Icon).HasColumnName("icon");
        events.Property(e => e.StartDate).HasColumnName("start_date");
        events.Property(e => e.EndDate).HasColumnName("end_date");
        events.Property(e => e.Note).HasColumnName("note");
        events.ToTable(t =>
        {
            t.HasCheckConstraint("ck_events_label", "btrim(name) <> '' AND btrim(icon) <> ''");
            t.HasCheckConstraint("ck_events_dates", "start_date <= end_date");
        });

        var participants = ConfigureOwnedRow<Participant>(model, "participants");
        participants.Property(p => p.Name).HasColumnName("name");
        participants.Property(p => p.Avatar).HasColumnName("avatar");
        participants.ToTable(t => t.HasCheckConstraint("ck_participants_name", "btrim(name) <> ''"));

        var transactions = ConfigureOwnedRow<Transaction>(model, "transactions");
        transactions.Property(x => x.WalletId).HasColumnName("wallet_id");
        transactions.Property(x => x.CategoryId).HasColumnName("category_id");
        transactions.Property(x => x.AmountMinor).HasColumnName("amount_minor");
        transactions.Property(x => x.OccurredAt).HasColumnName("occurred_at");
        transactions.Property(x => x.LocalDate).HasColumnName("local_date");
        transactions.Property(x => x.Note).HasColumnName("note");
        transactions.Property(x => x.GeneratedNote).HasColumnName("generated_note");
        transactions.Property(x => x.IncludeInReports).HasColumnName("include_in_reports");
        transactions.Property(x => x.ReportFlagOverridden).HasColumnName("report_flag_overridden").HasDefaultValue(false);
        transactions.Property(x => x.EventId).HasColumnName("event_id");
        transactions.Property(x => x.ParticipantId).HasColumnName("participant_id");
        transactions.Property(x => x.TransferDestinationId).HasColumnName("transfer_destination_id");
        transactions.Property(x => x.TransferFeeId).HasColumnName("transfer_fee_id");
        transactions.Property(x => x.TransferRate).HasColumnName("transfer_rate").HasPrecision(28, 16);
        transactions.Property(x => x.CreatedBy).HasColumnName("created_by");
        transactions.Property(x => x.LastEditedBy).HasColumnName("last_edited_by");
        transactions.ToTable(t =>
        {
            t.HasCheckConstraint("ck_transactions_amount", "amount_minor > 0");
            t.HasCheckConstraint("ck_transactions_destination", "transfer_destination_id <> id");
            t.HasCheckConstraint("ck_transactions_fee",
                "transfer_fee_id IS NULL OR (transfer_destination_id IS NOT NULL AND transfer_fee_id <> id AND transfer_fee_id <> transfer_destination_id)");
            t.HasCheckConstraint("ck_transactions_rate",
                "transfer_rate IS NULL OR (transfer_destination_id IS NOT NULL AND transfer_rate > 0 AND transfer_rate <> 'NaN')");
        });
        transactions.HasIndex(x => new { x.OwnerId, x.LocalDate });
        transactions.HasIndex(x => new { x.OwnerId, x.WalletId, x.LocalDate });
        transactions.HasIndex(x => new { x.OwnerId, x.ParticipantId, x.LocalDate }).HasFilter("participant_id IS NOT NULL");
        transactions.HasQueryFilter("VisibleWallet", x => !x.Wallet.IsDeleted);

        // Wallets always belong to the transaction owner. A category can also be global.
        transactions.HasOne(x => x.Wallet).WithMany()
            .HasForeignKey(x => new { x.OwnerId, x.WalletId })
            .HasPrincipalKey(w => new { w.OwnerId, w.Id }).OnDelete(DeleteBehavior.Restrict);
        transactions.HasOne(x => x.Category).WithMany()
            .HasForeignKey(x => x.CategoryId).OnDelete(DeleteBehavior.Restrict);
        transactions.HasOne<Event>().WithMany().HasForeignKey(x => new { x.OwnerId, x.EventId })
            .HasPrincipalKey(e => new { e.OwnerId, e.Id }).OnDelete(DeleteBehavior.Restrict);
        transactions.HasOne<Participant>().WithMany().HasForeignKey(x => new { x.OwnerId, x.ParticipantId })
            .HasPrincipalKey(p => new { p.OwnerId, p.Id }).OnDelete(DeleteBehavior.Restrict);
        // Only the outgoing transaction points to its counterpart, avoiding a circular insert.
        transactions.HasOne<Transaction>().WithOne()
            .HasForeignKey<Transaction>(x => new { x.OwnerId, x.TransferDestinationId })
            .HasPrincipalKey<Transaction>(x => new { x.OwnerId, x.Id }).OnDelete(DeleteBehavior.Restrict);
        transactions.HasIndex(x => new { x.OwnerId, x.TransferDestinationId }).IsUnique()
            .HasFilter("transfer_destination_id IS NOT NULL");
        transactions.HasOne<Transaction>().WithOne()
            .HasForeignKey<Transaction>(x => new { x.OwnerId, x.TransferFeeId })
            .HasPrincipalKey<Transaction>(x => new { x.OwnerId, x.Id }).OnDelete(DeleteBehavior.Restrict);
        transactions.HasIndex(x => new { x.OwnerId, x.TransferFeeId }).IsUnique()
            .HasFilter("transfer_fee_id IS NOT NULL");
        transactions.HasOne<User>().WithMany().HasForeignKey(x => x.CreatedBy).OnDelete(DeleteBehavior.Restrict);
        transactions.HasOne<User>().WithMany().HasForeignKey(x => x.LastEditedBy).OnDelete(DeleteBehavior.Restrict);
    }

    private static EntityTypeBuilder<T> ConfigureBaseRow<T>(ModelBuilder model, string table)
        where T : class, IBaseRow
    {
        var row = model.Entity<T>();
        row.ToTable(table, t => t.HasCheckConstraint($"ck_{table}_uuidv7", "coalesce(uuid_extract_version(id), 0) = 7"));
        row.Property(x => x.Id).HasColumnName("id").ValueGeneratedOnAdd();
        row.Property(x => x.ClientUpdatedAt).HasColumnName("client_updated_at");
        row.Property(x => x.UpdatedAt).HasColumnName("updated_at").ValueGeneratedOnAddOrUpdate();
        row.Property(x => x.IsDeleted).HasColumnName("is_deleted").IsConcurrencyToken();
        row.HasIndex(x => x.UpdatedAt);
        row.HasQueryFilter("Live", x => !x.IsDeleted);
        return row;
    }

    private EntityTypeBuilder<T> ConfigureOwnedRow<T>(ModelBuilder model, string table, bool allowSystemRows = false)
        where T : OwnedRow
    {
        var row = ConfigureBaseRow<T>(model, table);
        row.Property(x => x.OwnerId).HasColumnName("owner_id")
            .IsRequired(!allowSystemRows).IsConcurrencyToken(allowSystemRows);
        row.HasQueryFilter("Owner", x =>
            CurrentOwnerId != null && (x.OwnerId == CurrentOwnerId || (allowSystemRows && x.OwnerId == null)));
        row.HasOne<User>().WithMany().HasForeignKey(x => x.OwnerId).OnDelete(DeleteBehavior.Restrict);
        return row;
    }
}
