using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace OurMoney.Api.Migrations
{
    /// <inheritdoc />
    public partial class RefreshSessionCleanup : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            // Keep existing refresh cookies usable, but never extend a session on upgrade.
            migrationBuilder.Sql("""
                UPDATE refresh_sessions
                SET expires_at = CURRENT_TIMESTAMP + INTERVAL '720 hours'
                WHERE expires_at > CURRENT_TIMESTAMP + INTERVAL '720 hours';
                """);

            migrationBuilder.CreateIndex(
                name: "IX_refresh_sessions_expires_at",
                table: "refresh_sessions",
                column: "expires_at");

            migrationBuilder.CreateIndex(
                name: "IX_refresh_sessions_revoked_at",
                table: "refresh_sessions",
                column: "revoked_at",
                filter: "revoked_at IS NOT NULL");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_refresh_sessions_expires_at",
                table: "refresh_sessions");

            migrationBuilder.DropIndex(
                name: "IX_refresh_sessions_revoked_at",
                table: "refresh_sessions");
        }
    }
}
