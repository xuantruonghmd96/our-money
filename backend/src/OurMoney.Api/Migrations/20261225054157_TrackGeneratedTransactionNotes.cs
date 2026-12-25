using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class TrackGeneratedTransactionNotes : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(
                name: "generated_note",
                table: "transactions",
                type: "text",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "generated_note",
                table: "transactions");
        }
    }
}
