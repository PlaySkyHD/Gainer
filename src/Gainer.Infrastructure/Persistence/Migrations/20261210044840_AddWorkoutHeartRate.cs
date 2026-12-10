using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddWorkoutHeartRate : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<int[]>(
            name: "HeartRateBpm",
            schema: "training",
            table: "workouts",
            type: "integer[]",
            nullable: false,
            defaultValueSql: "'{}'::integer[]");

        migrationBuilder.AddColumn<string>(
            name: "HeartRateSensorName",
            schema: "training",
            table: "workouts",
            type: "character varying(100)",
            maxLength: 100,
            nullable: true);

        migrationBuilder.AddColumn<int>(
            name: "SampleIntervalSeconds",
            schema: "training",
            table: "workouts",
            type: "integer",
            nullable: false,
            defaultValue: 5);

        migrationBuilder.AddColumn<DateTime>(
            name: "CompletedAtUtc",
            schema: "training",
            table: "workout_sets",
            type: "timestamp with time zone",
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_workouts_sample_interval",
            schema: "training",
            table: "workouts",
            sql: "\"SampleIntervalSeconds\" BETWEEN 1 AND 60");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_workouts_sample_interval",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropColumn(
            name: "HeartRateBpm",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropColumn(
            name: "HeartRateSensorName",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropColumn(
            name: "SampleIntervalSeconds",
            schema: "training",
            table: "workouts");

        migrationBuilder.DropColumn(
            name: "CompletedAtUtc",
            schema: "training",
            table: "workout_sets");
    }
}
