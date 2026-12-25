using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddDailyRecovery : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "daily_recovery_days",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                LocalDate = table.Column<DateOnly>(type: "date", nullable: false),
                SleepMinutes = table.Column<int>(type: "integer", nullable: true),
                RestingHeartRateBpm = table.Column<int>(type: "integer", nullable: true),
                HrvSdnnMs = table.Column<int>(type: "integer", nullable: true),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_daily_recovery_days", x => x.Id);
                table.CheckConstraint("CK_daily_recovery_days_hrv", "\"HrvSdnnMs\" IS NULL OR (\"HrvSdnnMs\" >= 1 AND \"HrvSdnnMs\" <= 300)");
                table.CheckConstraint("CK_daily_recovery_days_resting_heart_rate", "\"RestingHeartRateBpm\" IS NULL OR (\"RestingHeartRateBpm\" >= 25 AND \"RestingHeartRateBpm\" <= 150)");
                table.CheckConstraint("CK_daily_recovery_days_sleep", "\"SleepMinutes\" IS NULL OR (\"SleepMinutes\" >= 1 AND \"SleepMinutes\" <= 1440)");
                table.ForeignKey(
                    name: "FK_daily_recovery_days_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_daily_recovery_days_UserId_LocalDate",
            schema: "tracking",
            table: "daily_recovery_days",
            columns: new[] { "UserId", "LocalDate" },
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "daily_recovery_days",
            schema: "tracking");
    }
}
