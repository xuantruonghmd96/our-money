using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class LinkTransferFees : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<Guid>(
                name: "transfer_fee_id",
                table: "transactions",
                type: "uuid",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_transactions_owner_id_transfer_fee_id",
                table: "transactions",
                columns: new[] { "owner_id", "transfer_fee_id" },
                unique: true,
                filter: "transfer_fee_id IS NOT NULL");

            migrationBuilder.AddCheckConstraint(
                name: "ck_transactions_fee",
                table: "transactions",
                sql: "transfer_fee_id IS NULL OR (transfer_destination_id IS NOT NULL AND transfer_fee_id <> id AND transfer_fee_id <> transfer_destination_id)");

            migrationBuilder.AddForeignKey(
                name: "FK_transactions_transactions_owner_id_transfer_fee_id",
                table: "transactions",
                columns: new[] { "owner_id", "transfer_fee_id" },
                principalTable: "transactions",
                principalColumns: new[] { "owner_id", "id" },
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_transactions_transactions_owner_id_transfer_fee_id",
                table: "transactions");

            migrationBuilder.DropIndex(
                name: "IX_transactions_owner_id_transfer_fee_id",
                table: "transactions");

            migrationBuilder.DropCheckConstraint(
                name: "ck_transactions_fee",
                table: "transactions");

            migrationBuilder.DropColumn(
                name: "transfer_fee_id",
                table: "transactions");
        }
    }
}
