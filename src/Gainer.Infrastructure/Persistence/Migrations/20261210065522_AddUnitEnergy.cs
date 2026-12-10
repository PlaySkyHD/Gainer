using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddUnitEnergy : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<string>(
            name: "EnergyAlgorithm",
            schema: "training",
            table: "workouts",
            type: "character varying(32)",
            maxLength: 32,
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "EnergyKcal",
            schema: "training",
            table: "workouts",
            type: "numeric(8,2)",
            precision: 8,
            scale: 2,
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "EnergyMethod",
            schema: "training",
            table: "workouts",
            type: "character varying(16)",
            maxLength: 16,
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "EnergyAlgorithm",
            schema: "training",
            table: "cardio_sessions",
            type: "character varying(32)",
            maxLength: 32,
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "EnergyMethod",
            schema: "training",
            table: "cardio_sessions",
            type: "character varying(16)",
            maxLength: 16,
            nullable: true);

        // Energy stored before #820 came from Apple Health (source healthKit) or was entered by hand.
        migrationBuilder.Sql(
            """
            UPDATE training.cardio_sessions
            SET "EnergyMethod" = CASE WHEN "Source" = 'healthKit' THEN 'imported' ELSE 'manual' END
            WHERE "EnergyKcal" IS NOT NULL;
            """);

        migrationBuilder.AddCheckConstraint(
            name: "CK_workouts_energy_method",
            schema: "training",
            table: "workouts",
            sql: "\"EnergyMethod\" IS NULL OR \"EnergyMethod\" IN ('manual', 'watch', 'imported', 'power', 'heartRate', 'speed', 'met')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_workouts_energy_method_with_energy",
            schema: "training",
            table: "workouts",
            sql: "(\"EnergyKcal\" IS NULL) = (\"EnergyMethod\" IS NULL)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_workouts_energy_range",
            schema: "training",
            table: "workouts",
            sql: "\"EnergyKcal\" IS NULL OR \"EnergyKcal\" BETWEEN 0 AND 20000");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_energy_method",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"EnergyMethod\" IS NULL OR \"EnergyMethod\" IN ('manual', 'watch', 'imported', 'power', 'heartRate', 'speed', 'met')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_energy_method_with_energy",
            schema: "training",
            table: "cardio_sessions",
            sql: "(\"EnergyKcal\" IS NULL) = (\"EnergyMethod\" IS NULL)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_energy_range",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"EnergyKcal\" IS NULL OR \"EnergyKcal\" BETWEEN 0 AND 20000");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_workouts_energy_method",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropCheckConstraint(
            name: "CK_workouts_energy_method_with_energy",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropCheckConstraint(
            name: "CK_workouts_energy_range",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_energy_method",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_energy_method_with_energy",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_energy_range",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "EnergyAlgorithm",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropColumn(
            name: "EnergyKcal",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropColumn(
            name: "EnergyMethod",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropColumn(
            name: "EnergyAlgorithm",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "EnergyMethod",
            schema: "training",
            table: "cardio_sessions");
    }
}
