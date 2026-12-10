using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddShareLinks : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "share_links",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                TokenHash = table.Column<byte[]>(type: "bytea", nullable: false),
                Kind = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                WorkoutId = table.Column<Guid>(type: "uuid", nullable: true),
                LocalDate = table.Column<DateOnly>(type: "date", nullable: true),
                Title = table.Column<string>(type: "character varying(120)", maxLength: 120, nullable: false),
                IncludeNotes = table.Column<bool>(type: "boolean", nullable: false),
                IncludeBodyWeight = table.Column<bool>(type: "boolean", nullable: false),
                IncludeMeals = table.Column<bool>(type: "boolean", nullable: false),
                DisplayName = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: true),
                Snapshot = table.Column<string>(type: "jsonb", nullable: false),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                ExpiresAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_share_links", x => x.Id);
                table.CheckConstraint("CK_share_links_display_name", "\"DisplayName\" IS NULL OR (length(trim(\"DisplayName\")) > 0 AND length(\"DisplayName\") <= 40)");
                table.CheckConstraint("CK_share_links_expiry", "\"ExpiresAtUtc\" IS NULL OR \"ExpiresAtUtc\" > \"CreatedAtUtc\"");
                table.CheckConstraint("CK_share_links_kind", "\"Kind\" IN ('Workout', 'Day')");
                table.CheckConstraint("CK_share_links_meals", "\"Kind\" = 'Day' OR NOT \"IncludeMeals\"");
                table.CheckConstraint("CK_share_links_target", "(\"Kind\" = 'Workout' AND \"WorkoutId\" IS NOT NULL AND \"LocalDate\" IS NULL) OR (\"Kind\" = 'Day' AND \"LocalDate\" IS NOT NULL AND \"WorkoutId\" IS NULL)");
                table.CheckConstraint("CK_share_links_title", "length(trim(\"Title\")) > 0 AND length(\"Title\") <= 120");
                table.CheckConstraint("CK_share_links_token_hash", "octet_length(\"TokenHash\") = 32");
                table.ForeignKey(
                    name: "FK_share_links_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_share_links_ExpiresAtUtc",
            schema: "tracking",
            table: "share_links",
            column: "ExpiresAtUtc");

        migrationBuilder.CreateIndex(
            name: "IX_share_links_TokenHash",
            schema: "tracking",
            table: "share_links",
            column: "TokenHash",
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_share_links_UserId_CreatedAtUtc",
            schema: "tracking",
            table: "share_links",
            columns: new[] { "UserId", "CreatedAtUtc" });
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "share_links",
            schema: "tracking");
    }
}
