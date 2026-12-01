using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddCheckInBodyComposition : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<decimal>(
            name: "BodyFatPercent",
            schema: "tracking",
            table: "daily_check_ins",
            type: "numeric(5,2)",
            precision: 5,
            scale: 2,
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "LeanBodyMassKg",
            schema: "tracking",
            table: "daily_check_ins",
            type: "numeric(6,2)",
            precision: 6,
            scale: 2,
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_daily_check_ins_body_fat",
            schema: "tracking",
            table: "daily_check_ins",
            sql: "\"BodyFatPercent\" IS NULL OR (\"BodyFatPercent\" > 0 AND \"BodyFatPercent\" <= 75)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_daily_check_ins_lean_body_mass",
            schema: "tracking",
            table: "daily_check_ins",
            sql: "\"LeanBodyMassKg\" IS NULL OR (\"LeanBodyMassKg\" > 0 AND \"LeanBodyMassKg\" <= 1000)");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_daily_check_ins_body_fat",
            schema: "tracking",
            table: "daily_check_ins");

        migrationBuilder.DropCheckConstraint(
            name: "CK_daily_check_ins_lean_body_mass",
            schema: "tracking",
            table: "daily_check_ins");

        migrationBuilder.DropColumn(
            name: "BodyFatPercent",
            schema: "tracking",
            table: "daily_check_ins");

        migrationBuilder.DropColumn(
            name: "LeanBodyMassKg",
            schema: "tracking",
            table: "daily_check_ins");
    }
}
