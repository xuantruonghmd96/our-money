using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class CompleteCoreModel : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_wallets_type",
                table: "wallets");

            migrationBuilder.DropCheckConstraint(
                name: "ck_categories_type",
                table: "categories");

            migrationBuilder.AddColumn<long>(
                name: "credit_limit_minor",
                table: "wallets",
                type: "bigint",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "icon",
                table: "wallets",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "is_archived",
                table: "wallets",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<string>(
                name: "base_currency",
                table: "users",
                type: "character varying(3)",
                maxLength: 3,
                nullable: false,
                defaultValue: "VND");

            migrationBuilder.AddColumn<string>(
                name: "language",
                table: "users",
                type: "text",
                nullable: false,
                defaultValue: "en");

            migrationBuilder.AddColumn<int>(
                name: "week_starts_on",
                table: "users",
                type: "integer",
                nullable: false,
                defaultValue: 1);

            migrationBuilder.AddColumn<Guid>(
                name: "event_id",
                table: "transactions",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "participant_id",
                table: "transactions",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "report_flag_overridden",
                table: "transactions",
                type: "boolean",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<Guid>(
                name: "transfer_destination_id",
                table: "transactions",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddColumn<decimal>(
                name: "transfer_rate",
                table: "transactions",
                type: "numeric(28,16)",
                precision: 28,
                scale: 16,
                nullable: true);

            migrationBuilder.AddColumn<bool>(
                name: "applies_to_all_wallets",
                table: "categories",
                type: "boolean",
                nullable: false,
                defaultValue: true);

            migrationBuilder.AddColumn<string>(
                name: "debt_direction",
                table: "categories",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "icon",
                table: "categories",
                type: "text",
                nullable: true);

            migrationBuilder.AddColumn<Guid>(
                name: "parent_id",
                table: "categories",
                type: "uuid",
                nullable: true);

            migrationBuilder.AddUniqueConstraint(
                name: "AK_transactions_owner_id_id",
                table: "transactions",
                columns: new[] { "owner_id", "id" });

            migrationBuilder.CreateTable(
                name: "category_wallets",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    category_id = table.Column<Guid>(type: "uuid", nullable: false),
                    wallet_id = table.Column<Guid>(type: "uuid", nullable: false),
                    owner_id = table.Column<Guid>(type: "uuid", nullable: false),
                    client_updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    is_deleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_category_wallets", x => x.id);
                    table.CheckConstraint("ck_category_wallets_uuidv7", "coalesce(uuid_extract_version(id), 0) = 7");
                    table.ForeignKey(
                        name: "FK_category_wallets_categories_category_id",
                        column: x => x.category_id,
                        principalTable: "categories",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_category_wallets_users_owner_id",
                        column: x => x.owner_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_category_wallets_wallets_owner_id_wallet_id",
                        columns: x => new { x.owner_id, x.wallet_id },
                        principalTable: "wallets",
                        principalColumns: new[] { "owner_id", "id" },
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "events",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    name = table.Column<string>(type: "text", nullable: false),
                    icon = table.Column<string>(type: "text", nullable: false),
                    start_date = table.Column<DateOnly>(type: "date", nullable: true),
                    end_date = table.Column<DateOnly>(type: "date", nullable: true),
                    note = table.Column<string>(type: "text", nullable: true),
                    owner_id = table.Column<Guid>(type: "uuid", nullable: false),
                    client_updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    is_deleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_events", x => x.id);
                    table.UniqueConstraint("AK_events_owner_id_id", x => new { x.owner_id, x.id });
                    table.CheckConstraint("ck_events_dates", "start_date <= end_date");
                    table.CheckConstraint("ck_events_label", "btrim(name) <> '' AND btrim(icon) <> ''");
                    table.CheckConstraint("ck_events_uuidv7", "coalesce(uuid_extract_version(id), 0) = 7");
                    table.ForeignKey(
                        name: "FK_events_users_owner_id",
                        column: x => x.owner_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateTable(
                name: "participants",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    name = table.Column<string>(type: "text", nullable: false),
                    avatar = table.Column<string>(type: "text", nullable: true),
                    owner_id = table.Column<Guid>(type: "uuid", nullable: false),
                    client_updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    is_deleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_participants", x => x.id);
                    table.UniqueConstraint("AK_participants_owner_id_id", x => new { x.owner_id, x.id });
                    table.CheckConstraint("ck_participants_name", "btrim(name) <> ''");
                    table.CheckConstraint("ck_participants_uuidv7", "coalesce(uuid_extract_version(id), 0) = 7");
                    table.ForeignKey(
                        name: "FK_participants_users_owner_id",
                        column: x => x.owner_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.AddCheckConstraint(
                name: "ck_wallets_credit_limit",
                table: "wallets",
                sql: "credit_limit_minor IS NULL OR (type = 'credit' AND credit_limit_minor >= 0)");

            migrationBuilder.AddCheckConstraint(
                name: "ck_wallets_type",
                table: "wallets",
                sql: "type IN ('regular', 'credit')");

            migrationBuilder.AddCheckConstraint(
                name: "ck_users_base_currency",
                table: "users",
                sql: "base_currency ~ '^[A-Z]{3}$'");

            migrationBuilder.AddCheckConstraint(
                name: "ck_users_language",
                table: "users",
                sql: "language IN ('en', 'vi')");

            migrationBuilder.AddCheckConstraint(
                name: "ck_users_week_starts_on",
                table: "users",
                sql: "week_starts_on BETWEEN 0 AND 6");

            migrationBuilder.CreateIndex(
                name: "IX_transactions_owner_id_event_id",
                table: "transactions",
                columns: new[] { "owner_id", "event_id" });

            migrationBuilder.CreateIndex(
                name: "IX_transactions_owner_id_participant_id_local_date",
                table: "transactions",
                columns: new[] { "owner_id", "participant_id", "local_date" },
                filter: "participant_id IS NOT NULL");

            migrationBuilder.CreateIndex(
                name: "IX_transactions_owner_id_transfer_destination_id",
                table: "transactions",
                columns: new[] { "owner_id", "transfer_destination_id" },
                unique: true,
                filter: "transfer_destination_id IS NOT NULL");

            migrationBuilder.AddCheckConstraint(
                name: "ck_transactions_destination",
                table: "transactions",
                sql: "transfer_destination_id <> id");

            migrationBuilder.AddCheckConstraint(
                name: "ck_transactions_rate",
                table: "transactions",
                sql: "transfer_rate IS NULL OR (transfer_destination_id IS NOT NULL AND transfer_rate > 0 AND transfer_rate <> 'NaN')");

            migrationBuilder.CreateIndex(
                name: "IX_categories_parent_id",
                table: "categories",
                column: "parent_id");

            migrationBuilder.AddCheckConstraint(
                name: "ck_categories_system_scope",
                table: "categories",
                sql: "owner_id IS NOT NULL OR (parent_id IS NULL AND applies_to_all_wallets)");

            migrationBuilder.AddCheckConstraint(
                name: "ck_categories_type",
                table: "categories",
                sql: "(type IN ('income', 'expense') AND debt_direction IS NULL) OR\n(type = 'debt' AND owner_id IS NULL AND debt_direction IS NOT NULL AND (\n    (system_key IN ('debt.lend', 'debt.repay') AND debt_direction = 'outflow') OR\n    (system_key IN ('debt.collect', 'debt.borrow') AND debt_direction = 'inflow')))");

            migrationBuilder.CreateIndex(
                name: "IX_category_wallets_category_id_wallet_id",
                table: "category_wallets",
                columns: new[] { "category_id", "wallet_id" },
                unique: true,
                filter: "NOT is_deleted");

            migrationBuilder.CreateIndex(
                name: "IX_category_wallets_owner_id_wallet_id",
                table: "category_wallets",
                columns: new[] { "owner_id", "wallet_id" });

            migrationBuilder.CreateIndex(
                name: "IX_category_wallets_updated_at",
                table: "category_wallets",
                column: "updated_at");

            migrationBuilder.CreateIndex(
                name: "IX_events_updated_at",
                table: "events",
                column: "updated_at");

            migrationBuilder.CreateIndex(
                name: "IX_participants_updated_at",
                table: "participants",
                column: "updated_at");

            migrationBuilder.AddForeignKey(
                name: "FK_categories_categories_parent_id",
                table: "categories",
                column: "parent_id",
                principalTable: "categories",
                principalColumn: "id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_transactions_events_owner_id_event_id",
                table: "transactions",
                columns: new[] { "owner_id", "event_id" },
                principalTable: "events",
                principalColumns: new[] { "owner_id", "id" },
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_transactions_participants_owner_id_participant_id",
                table: "transactions",
                columns: new[] { "owner_id", "participant_id" },
                principalTable: "participants",
                principalColumns: new[] { "owner_id", "id" },
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_transactions_transactions_owner_id_transfer_destination_id",
                table: "transactions",
                columns: new[] { "owner_id", "transfer_destination_id" },
                principalTable: "transactions",
                principalColumns: new[] { "owner_id", "id" },
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.Sql("""
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON category_wallets
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON events
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON participants
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

                -- M0 entries defaulted to included. Preserve explicit exclusions.
                UPDATE transactions SET report_flag_overridden = true WHERE NOT include_in_reports;

                -- EF alternate keys cannot contain a nullable owner. Only custom
                -- categories can have wallet assignments.
                ALTER TABLE categories ADD CONSTRAINT uq_categories_owner_id_id UNIQUE (owner_id, id);
                ALTER TABLE category_wallets ADD CONSTRAINT fk_category_wallets_owned_category
                    FOREIGN KEY (owner_id, category_id) REFERENCES categories (owner_id, id);

                CREATE FUNCTION check_category_parent() RETURNS trigger LANGUAGE plpgsql AS $$
                BEGIN
                    IF NEW.parent_id IS NOT NULL THEN
                        PERFORM FROM categories
                            WHERE id = NEW.parent_id AND id <> NEW.id AND parent_id IS NULL
                              AND type = NEW.type AND (owner_id IS NULL OR owner_id = NEW.owner_id)
                              AND (NOT is_deleted OR NEW.is_deleted)
                            FOR UPDATE;
                        IF NOT FOUND THEN
                            RAISE EXCEPTION 'Invalid category parent' USING ERRCODE = '23503';
                        END IF;
                    END IF;
                    IF EXISTS (SELECT FROM categories WHERE parent_id = NEW.id AND NOT is_deleted
                               AND (NEW.parent_id IS NOT NULL OR type <> NEW.type)) THEN
                        RAISE EXCEPTION 'Invalid category depth or type' USING ERRCODE = '23514';
                    END IF;
                    RETURN NEW;
                END;
                $$;
                CREATE TRIGGER check_category_parent BEFORE INSERT OR UPDATE OF parent_id, type ON categories
                    FOR EACH ROW EXECUTE FUNCTION check_category_parent();
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("""
                DROP TRIGGER check_category_parent ON categories;
                DROP FUNCTION check_category_parent();
                ALTER TABLE category_wallets DROP CONSTRAINT fk_category_wallets_owned_category;
                ALTER TABLE categories DROP CONSTRAINT uq_categories_owner_id_id;
                ALTER TABLE categories DISABLE TRIGGER protect_category_ownership;
                DELETE FROM categories WHERE type = 'debt' AND owner_id IS NULL;
                ALTER TABLE categories ENABLE TRIGGER protect_category_ownership;
                """);

            migrationBuilder.DropForeignKey(
                name: "FK_categories_categories_parent_id",
                table: "categories");

            migrationBuilder.DropForeignKey(
                name: "FK_transactions_events_owner_id_event_id",
                table: "transactions");

            migrationBuilder.DropForeignKey(
                name: "FK_transactions_participants_owner_id_participant_id",
                table: "transactions");

            migrationBuilder.DropForeignKey(
                name: "FK_transactions_transactions_owner_id_transfer_destination_id",
                table: "transactions");

            migrationBuilder.DropTable(
                name: "category_wallets");

            migrationBuilder.DropTable(
                name: "events");

            migrationBuilder.DropTable(
                name: "participants");

            migrationBuilder.DropCheckConstraint(
                name: "ck_wallets_credit_limit",
                table: "wallets");

            migrationBuilder.DropCheckConstraint(
                name: "ck_wallets_type",
                table: "wallets");

            migrationBuilder.DropCheckConstraint(
                name: "ck_users_base_currency",
                table: "users");

            migrationBuilder.DropCheckConstraint(
                name: "ck_users_language",
                table: "users");

            migrationBuilder.DropCheckConstraint(
                name: "ck_users_week_starts_on",
                table: "users");

            migrationBuilder.DropUniqueConstraint(
                name: "AK_transactions_owner_id_id",
                table: "transactions");

            migrationBuilder.DropIndex(
                name: "IX_transactions_owner_id_event_id",
                table: "transactions");

            migrationBuilder.DropIndex(
                name: "IX_transactions_owner_id_participant_id_local_date",
                table: "transactions");

            migrationBuilder.DropIndex(
                name: "IX_transactions_owner_id_transfer_destination_id",
                table: "transactions");

            migrationBuilder.DropCheckConstraint(
                name: "ck_transactions_destination",
                table: "transactions");

            migrationBuilder.DropCheckConstraint(
                name: "ck_transactions_rate",
                table: "transactions");

            migrationBuilder.DropIndex(
                name: "IX_categories_parent_id",
                table: "categories");

            migrationBuilder.DropCheckConstraint(
                name: "ck_categories_system_scope",
                table: "categories");

            migrationBuilder.DropCheckConstraint(
                name: "ck_categories_type",
                table: "categories");

            migrationBuilder.DropColumn(
                name: "credit_limit_minor",
                table: "wallets");

            migrationBuilder.DropColumn(
                name: "icon",
                table: "wallets");

            migrationBuilder.DropColumn(
                name: "is_archived",
                table: "wallets");

            migrationBuilder.DropColumn(
                name: "base_currency",
                table: "users");

            migrationBuilder.DropColumn(
                name: "language",
                table: "users");

            migrationBuilder.DropColumn(
                name: "week_starts_on",
                table: "users");

            migrationBuilder.DropColumn(
                name: "event_id",
                table: "transactions");

            migrationBuilder.DropColumn(
                name: "participant_id",
                table: "transactions");

            migrationBuilder.DropColumn(
                name: "report_flag_overridden",
                table: "transactions");

            migrationBuilder.DropColumn(
                name: "transfer_destination_id",
                table: "transactions");

            migrationBuilder.DropColumn(
                name: "transfer_rate",
                table: "transactions");

            migrationBuilder.DropColumn(
                name: "applies_to_all_wallets",
                table: "categories");

            migrationBuilder.DropColumn(
                name: "debt_direction",
                table: "categories");

            migrationBuilder.DropColumn(
                name: "icon",
                table: "categories");

            migrationBuilder.DropColumn(
                name: "parent_id",
                table: "categories");

            migrationBuilder.AddCheckConstraint(
                name: "ck_wallets_type",
                table: "wallets",
                sql: "type = 'regular'");

            migrationBuilder.AddCheckConstraint(
                name: "ck_categories_type",
                table: "categories",
                sql: "type IN ('income', 'expense')");
        }
    }
}
