using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddUserMemory : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "user_memory_entries",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                Category = table.Column<string>(type: "character varying(24)", maxLength: 24, nullable: false),
                Text = table.Column<string>(type: "character varying(300)", maxLength: 300, nullable: false),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_user_memory_entries", x => x.Id);
                table.CheckConstraint("CK_user_memory_entries_category", "\"Category\" IN ('Health', 'Equipment', 'Availability', 'Experience', 'ExercisePreference', 'Sport', 'Nutrition', 'Supplements', 'Goal', 'Observation', 'Other')");
                table.CheckConstraint("CK_user_memory_entries_text", "length(trim(\"Text\")) > 0 AND length(\"Text\") <= 300");
                table.ForeignKey(
                    name: "FK_user_memory_entries_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_user_memory_entries_UserId_Category",
            schema: "tracking",
            table: "user_memory_entries",
            columns: new[] { "UserId", "Category" });
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "user_memory_entries",
            schema: "tracking");
    }
}
