using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddBodyMeasurements : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "body_measurement_days",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                LocalDate = table.Column<DateOnly>(type: "date", nullable: false),
                WaistCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                HipCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                ChestCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                UpperArmLeftCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                UpperArmRightCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                ThighLeftCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                ThighRightCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_body_measurement_days", x => x.Id);
                table.CheckConstraint("CK_body_measurement_days_Chest", "\"ChestCm\" IS NULL OR (\"ChestCm\" >= 40 AND \"ChestCm\" <= 250)");
                table.CheckConstraint("CK_body_measurement_days_Hip", "\"HipCm\" IS NULL OR (\"HipCm\" >= 40 AND \"HipCm\" <= 250)");
                table.CheckConstraint("CK_body_measurement_days_ThighLeft", "\"ThighLeftCm\" IS NULL OR (\"ThighLeftCm\" >= 20 AND \"ThighLeftCm\" <= 150)");
                table.CheckConstraint("CK_body_measurement_days_ThighRight", "\"ThighRightCm\" IS NULL OR (\"ThighRightCm\" >= 20 AND \"ThighRightCm\" <= 150)");
                table.CheckConstraint("CK_body_measurement_days_UpperArmLeft", "\"UpperArmLeftCm\" IS NULL OR (\"UpperArmLeftCm\" >= 10 AND \"UpperArmLeftCm\" <= 100)");
                table.CheckConstraint("CK_body_measurement_days_UpperArmRight", "\"UpperArmRightCm\" IS NULL OR (\"UpperArmRightCm\" >= 10 AND \"UpperArmRightCm\" <= 100)");
                table.CheckConstraint("CK_body_measurement_days_Waist", "\"WaistCm\" IS NULL OR (\"WaistCm\" >= 40 AND \"WaistCm\" <= 250)");
                table.ForeignKey(
                    name: "FK_body_measurement_days_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_body_measurement_days_UserId_LocalDate",
            schema: "tracking",
            table: "body_measurement_days",
            columns: new[] { "UserId", "LocalDate" },
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "body_measurement_days",
            schema: "tracking");
    }
}
