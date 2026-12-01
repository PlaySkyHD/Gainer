using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddDailyActivityAndCardioSource : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<string>(
            name: "Source",
            schema: "training",
            table: "cardio_sessions",
            type: "character varying(32)",
            maxLength: 32,
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "SourceName",
            schema: "training",
            table: "cardio_sessions",
            type: "character varying(100)",
            maxLength: 100,
            nullable: true);

        migrationBuilder.CreateTable(
            name: "daily_activity_days",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                LocalDate = table.Column<DateOnly>(type: "date", nullable: false),
                Steps = table.Column<int>(type: "integer", nullable: true),
                ActiveEnergyKcal = table.Column<int>(type: "integer", nullable: true),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_daily_activity_days", x => x.Id);
                table.CheckConstraint("CK_daily_activity_days_active_energy", "\"ActiveEnergyKcal\" IS NULL OR (\"ActiveEnergyKcal\" >= 0 AND \"ActiveEnergyKcal\" <= 20000)");
                table.CheckConstraint("CK_daily_activity_days_steps", "\"Steps\" IS NULL OR (\"Steps\" >= 0 AND \"Steps\" <= 200000)");
                table.ForeignKey(
                    name: "FK_daily_activity_days_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_source",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"Source\" IS NULL OR \"Source\" IN ('healthKit')");

        migrationBuilder.CreateIndex(
            name: "IX_daily_activity_days_UserId_LocalDate",
            schema: "tracking",
            table: "daily_activity_days",
            columns: new[] { "UserId", "LocalDate" },
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "daily_activity_days",
            schema: "tracking");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_source",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "Source",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "SourceName",
            schema: "training",
            table: "cardio_sessions");
    }
}
