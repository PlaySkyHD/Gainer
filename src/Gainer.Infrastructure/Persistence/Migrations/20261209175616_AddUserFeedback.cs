using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddUserFeedback : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "feedback",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                Category = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                Area = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: true),
                Text = table.Column<string>(type: "character varying(2000)", maxLength: 2000, nullable: false),
                Source = table.Column<string>(type: "character varying(8)", maxLength: 8, nullable: false),
                Client = table.Column<string>(type: "character varying(100)", maxLength: 100, nullable: true),
                Status = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                StatusChangedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_feedback", x => x.Id);
                table.CheckConstraint("CK_feedback_area", "\"Area\" IS NULL OR length(\"Area\") <= 100");
                table.CheckConstraint("CK_feedback_category", "\"Category\" IN ('Bug', 'Wish', 'Question')");
                table.CheckConstraint("CK_feedback_client", "\"Client\" IS NULL OR length(\"Client\") <= 100");
                table.CheckConstraint("CK_feedback_source", "\"Source\" IN ('App', 'Mcp')");
                table.CheckConstraint("CK_feedback_status", "\"Status\" IN ('New', 'Seen', 'Adopted', 'Discarded')");
                table.CheckConstraint("CK_feedback_text", "length(trim(\"Text\")) > 0 AND length(\"Text\") <= 2000");
                table.ForeignKey(
                    name: "FK_feedback_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_feedback_Status_CreatedAtUtc",
            schema: "tracking",
            table: "feedback",
            columns: new[] { "Status", "CreatedAtUtc" });

        migrationBuilder.CreateIndex(
            name: "IX_feedback_UserId_CreatedAtUtc",
            schema: "tracking",
            table: "feedback",
            columns: new[] { "UserId", "CreatedAtUtc" });
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "feedback",
            schema: "tracking");
    }
}
