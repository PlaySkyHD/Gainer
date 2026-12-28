using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddPlanRepetitionTarget : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<int>(
            name: "TargetRepetitionsHigh",
            schema: "training",
            table: "training_plan_entries",
            type: "integer",
            nullable: true);

        migrationBuilder.AddColumn<int>(
            name: "TargetRepetitionsLow",
            schema: "training",
            table: "training_plan_entries",
            type: "integer",
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_training_plan_entries_target_repetitions",
            schema: "training",
            table: "training_plan_entries",
            sql: "(\"TargetRepetitionsLow\" IS NULL AND \"TargetRepetitionsHigh\" IS NULL) OR (\"TargetRepetitionsLow\" IS NOT NULL AND \"TargetRepetitionsHigh\" IS NOT NULL AND \"TargetRepetitionsLow\" >= 1 AND \"TargetRepetitionsLow\" <= \"TargetRepetitionsHigh\" AND \"TargetRepetitionsHigh\" <= 100)");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_training_plan_entries_target_repetitions",
            schema: "training",
            table: "training_plan_entries");

        migrationBuilder.DropColumn(
            name: "TargetRepetitionsHigh",
            schema: "training",
            table: "training_plan_entries");

        migrationBuilder.DropColumn(
            name: "TargetRepetitionsLow",
            schema: "training",
            table: "training_plan_entries");
    }
}
