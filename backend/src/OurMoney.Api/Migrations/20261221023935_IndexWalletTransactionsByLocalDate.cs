using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class IndexWalletTransactionsByLocalDate : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_transactions_owner_id_wallet_id",
                table: "transactions");

            migrationBuilder.CreateIndex(
                name: "IX_transactions_owner_id_wallet_id_local_date",
                table: "transactions",
                columns: new[] { "owner_id", "wallet_id", "local_date" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_transactions_owner_id_wallet_id_local_date",
                table: "transactions");

            migrationBuilder.CreateIndex(
                name: "IX_transactions_owner_id_wallet_id",
                table: "transactions",
                columns: new[] { "owner_id", "wallet_id" });
        }
    }
}
