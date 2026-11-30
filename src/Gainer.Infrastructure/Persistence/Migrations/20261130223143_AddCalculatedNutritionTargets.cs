using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddCalculatedNutritionTargets : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_nutrition_target_versions_origin",
            schema: "tracking",
            table: "nutrition_target_versions");

        migrationBuilder.AddColumn<Guid>(
            name: "BodyGoalId",
            schema: "tracking",
            table: "nutrition_target_versions",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "Derivation",
            schema: "tracking",
            table: "nutrition_target_versions",
            type: "jsonb",
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_nutrition_target_versions_calculated_metadata",
            schema: "tracking",
            table: "nutrition_target_versions",
            sql: "\"Origin\" <> 'Calculated' OR (\"AlgorithmVersion\" IS NOT NULL AND \"Reason\" IS NOT NULL AND \"Derivation\" IS NOT NULL AND jsonb_typeof(\"Derivation\") = 'object')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_nutrition_target_versions_manual_metadata",
            schema: "tracking",
            table: "nutrition_target_versions",
            sql: "\"Origin\" <> 'Manual' OR (\"AlgorithmVersion\" IS NULL AND \"Reason\" IS NULL AND \"BodyGoalId\" IS NULL AND \"Derivation\" IS NULL)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_nutrition_target_versions_origin",
            schema: "tracking",
            table: "nutrition_target_versions",
            sql: "\"Origin\" IN ('Manual', 'Calculated')");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_nutrition_target_versions_calculated_metadata",
            schema: "tracking",
            table: "nutrition_target_versions");

        migrationBuilder.DropCheckConstraint(
            name: "CK_nutrition_target_versions_manual_metadata",
            schema: "tracking",
            table: "nutrition_target_versions");

        migrationBuilder.DropCheckConstraint(
            name: "CK_nutrition_target_versions_origin",
            schema: "tracking",
            table: "nutrition_target_versions");

        migrationBuilder.DropColumn(
            name: "BodyGoalId",
            schema: "tracking",
            table: "nutrition_target_versions");

        migrationBuilder.DropColumn(
            name: "Derivation",
            schema: "tracking",
            table: "nutrition_target_versions");

        migrationBuilder.AddCheckConstraint(
            name: "CK_nutrition_target_versions_origin",
            schema: "tracking",
            table: "nutrition_target_versions",
            sql: "\"Origin\" = 'Manual'");
    }
}
