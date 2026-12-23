using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class UserCategorySettings : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "user_category_settings",
                columns: table => new
                {
                    id = table.Column<Guid>(type: "uuid", nullable: false),
                    category_id = table.Column<Guid>(type: "uuid", nullable: false),
                    hidden_from_creation = table.Column<bool>(type: "boolean", nullable: false),
                    restrict_system_wallets = table.Column<bool>(type: "boolean", nullable: false),
                    owner_id = table.Column<Guid>(type: "uuid", nullable: false),
                    client_updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    updated_at = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                    is_deleted = table.Column<bool>(type: "boolean", nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_user_category_settings", x => x.id);
                    table.CheckConstraint("ck_user_category_settings_uuidv7", "coalesce(uuid_extract_version(id), 0) = 7");
                    table.ForeignKey(
                        name: "FK_user_category_settings_categories_category_id",
                        column: x => x.category_id,
                        principalTable: "categories",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                    table.ForeignKey(
                        name: "FK_user_category_settings_users_owner_id",
                        column: x => x.owner_id,
                        principalTable: "users",
                        principalColumn: "id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "IX_user_category_settings_category_id",
                table: "user_category_settings",
                column: "category_id");

            migrationBuilder.CreateIndex(
                name: "IX_user_category_settings_owner_id_category_id",
                table: "user_category_settings",
                columns: new[] { "owner_id", "category_id" },
                unique: true,
                filter: "NOT is_deleted");

            migrationBuilder.CreateIndex(
                name: "IX_user_category_settings_updated_at",
                table: "user_category_settings",
                column: "updated_at");

            // Use the same owner-or-system check as transaction references. The composite
            // wallet FK still enforces that every selected wallet belongs to this owner.
            migrationBuilder.Sql("""
                CREATE TRIGGER set_updated_at BEFORE INSERT OR UPDATE ON user_category_settings
                    FOR EACH ROW EXECUTE FUNCTION set_updated_at();
                ALTER TABLE category_wallets DROP CONSTRAINT fk_category_wallets_owned_category;
                CREATE TRIGGER check_wallet_category BEFORE INSERT OR UPDATE OF category_id, owner_id ON category_wallets
                    FOR EACH ROW EXECUTE FUNCTION check_transaction_category();
                CREATE TRIGGER check_settings_category BEFORE INSERT OR UPDATE OF category_id, owner_id ON user_category_settings
                    FOR EACH ROW EXECUTE FUNCTION check_transaction_category();
                """);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            // Restoring the old constraint refuses a downgrade with shared assignments.
            migrationBuilder.Sql("""
                DROP TRIGGER check_wallet_category ON category_wallets;
                ALTER TABLE category_wallets ADD CONSTRAINT fk_category_wallets_owned_category
                    FOREIGN KEY (owner_id, category_id) REFERENCES categories (owner_id, id);
                """);

            migrationBuilder.DropTable(
                name: "user_category_settings");
        }
    }
}
