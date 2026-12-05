using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddTrainingRestSettings : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "training_rest_settings",
            schema: "training",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                WarmupRestSeconds = table.Column<int>(type: "integer", nullable: false),
                NormalRestSeconds = table.Column<int>(type: "integer", nullable: false),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_training_rest_settings", x => x.Id);
                table.CheckConstraint("CK_training_rest_settings_normal_rest", "\"NormalRestSeconds\" >= 5 AND \"NormalRestSeconds\" <= 1800");
                table.CheckConstraint("CK_training_rest_settings_warmup_rest", "\"WarmupRestSeconds\" >= 5 AND \"WarmupRestSeconds\" <= 1800");
                table.ForeignKey(
                    name: "FK_training_rest_settings_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_training_rest_settings_UserId",
            schema: "training",
            table: "training_rest_settings",
            column: "UserId",
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "training_rest_settings",
            schema: "training");
    }
}
