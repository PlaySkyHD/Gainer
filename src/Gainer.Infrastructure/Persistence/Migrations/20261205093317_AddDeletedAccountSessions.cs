using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddDeletedAccountSessions : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "deleted_account_sessions",
            schema: "identity",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                AccountId = table.Column<Guid>(type: "uuid", nullable: false),
                RefreshTokenHash = table.Column<byte[]>(type: "bytea", nullable: false),
                PreviousRefreshTokenHash = table.Column<byte[]>(type: "bytea", nullable: true),
                DeletedAt = table.Column<DateTimeOffset>(type: "timestamp with time zone", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_deleted_account_sessions", x => x.Id);
                table.CheckConstraint("CK_identity_deleted_account_sessions_token_hash", "octet_length(\"RefreshTokenHash\") = 32");
            });

        migrationBuilder.CreateIndex(
            name: "IX_deleted_account_sessions_DeletedAt",
            schema: "identity",
            table: "deleted_account_sessions",
            column: "DeletedAt");

        migrationBuilder.CreateIndex(
            name: "IX_deleted_account_sessions_PreviousRefreshTokenHash",
            schema: "identity",
            table: "deleted_account_sessions",
            column: "PreviousRefreshTokenHash");

        migrationBuilder.CreateIndex(
            name: "IX_deleted_account_sessions_RefreshTokenHash",
            schema: "identity",
            table: "deleted_account_sessions",
            column: "RefreshTokenHash",
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "deleted_account_sessions",
            schema: "identity");
    }
}
