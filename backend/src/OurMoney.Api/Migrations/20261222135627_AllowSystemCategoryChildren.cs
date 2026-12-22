using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class AllowSystemCategoryChildren : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_categories_system_scope",
                table: "categories");

            migrationBuilder.AddCheckConstraint(
                name: "ck_categories_system_scope",
                table: "categories",
                sql: "owner_id IS NOT NULL OR (applies_to_all_wallets AND (parent_id IS NULL OR type IN ('income', 'expense')))");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_categories_system_scope",
                table: "categories");

            migrationBuilder.AddCheckConstraint(
                name: "ck_categories_system_scope",
                table: "categories",
                sql: "owner_id IS NOT NULL OR (parent_id IS NULL AND applies_to_all_wallets)");
        }
    }
}
