using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddTimedSets : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_exercises_type",
            schema: "training",
            table: "exercises");

        migrationBuilder.AddColumn<int>(
            name: "DistanceMeters",
            schema: "training",
            table: "workout_sets",
            type: "integer",
            nullable: true);

        migrationBuilder.AddColumn<int>(
            name: "DurationSeconds",
            schema: "training",
            table: "workout_sets",
            type: "integer",
            nullable: true);

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("236f46fc-a6a9-58c0-835a-6fe98a944ec4"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("3a809a9a-4f9c-596f-884f-0a4884f1ef3f"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("3c3c50c3-fca4-5f55-be01-49bb50052867"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("5c87b91b-f76a-5c95-9e96-c2a98047c9ec"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("5f1f95c5-724c-5ff5-9778-a0d901138e25"),
            column: "ExerciseType",
            value: "carry");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("685467b8-c7ae-5d44-8381-e46ec99f81ff"),
            column: "ExerciseType",
            value: "carry");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("6b62c2b9-06dc-568e-b809-440bf2fbb52d"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("8769c45b-6f9a-58da-91a6-591111a1a303"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("8a8727ab-cecb-5105-9503-d49b97599b71"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("98b291c1-cebe-57e9-805e-ef2894c3403f"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("9c355938-a1e2-53ec-ac36-6f12aa485dc5"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("9f95d656-4a77-556f-aab5-a363e9c83d6b"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("a4acfc8b-53a6-5324-951f-9e31cae6dfbe"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("b364cfe7-d490-5d0e-bf06-27a3a0d23aee"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("c6274093-fa64-50c2-a49a-4903795f5f54"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("cd36f8b8-b49e-55c6-8879-b7fa5bf4941a"),
            column: "ExerciseType",
            value: "durationLoaded");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("cfe7a4aa-fd09-5af8-8cca-1c92feb7b927"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("e218ff8a-a6d2-541d-babe-3b6fff7715d5"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("f2d5f411-9fec-5ffb-b88e-2de4ad41939b"),
            column: "ExerciseType",
            value: "duration");

        migrationBuilder.AddCheckConstraint(
            name: "CK_workout_sets_distance",
            schema: "training",
            table: "workout_sets",
            sql: "\"DistanceMeters\" IS NULL OR (\"DistanceMeters\" >= 1 AND \"DistanceMeters\" <= 10000)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_workout_sets_duration",
            schema: "training",
            table: "workout_sets",
            sql: "\"DurationSeconds\" IS NULL OR (\"DurationSeconds\" >= 1 AND \"DurationSeconds\" <= 7200)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_exercises_type",
            schema: "training",
            table: "exercises",
            sql: "\"ExerciseType\" IN ('strength', 'bodyweightLoaded', 'bodyweightOnly', 'assisted', 'duration', 'durationLoaded', 'carry')");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_workout_sets_distance",
            schema: "training",
            table: "workout_sets");

        migrationBuilder.DropCheckConstraint(
            name: "CK_workout_sets_duration",
            schema: "training",
            table: "workout_sets");

        migrationBuilder.DropCheckConstraint(
            name: "CK_exercises_type",
            schema: "training",
            table: "exercises");

        migrationBuilder.DropColumn(
            name: "DistanceMeters",
            schema: "training",
            table: "workout_sets");

        migrationBuilder.DropColumn(
            name: "DurationSeconds",
            schema: "training",
            table: "workout_sets");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("236f46fc-a6a9-58c0-835a-6fe98a944ec4"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("3a809a9a-4f9c-596f-884f-0a4884f1ef3f"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("3c3c50c3-fca4-5f55-be01-49bb50052867"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("5c87b91b-f76a-5c95-9e96-c2a98047c9ec"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("5f1f95c5-724c-5ff5-9778-a0d901138e25"),
            column: "ExerciseType",
            value: "strength");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("685467b8-c7ae-5d44-8381-e46ec99f81ff"),
            column: "ExerciseType",
            value: "strength");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("6b62c2b9-06dc-568e-b809-440bf2fbb52d"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("8769c45b-6f9a-58da-91a6-591111a1a303"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("8a8727ab-cecb-5105-9503-d49b97599b71"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("98b291c1-cebe-57e9-805e-ef2894c3403f"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("9c355938-a1e2-53ec-ac36-6f12aa485dc5"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("9f95d656-4a77-556f-aab5-a363e9c83d6b"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("a4acfc8b-53a6-5324-951f-9e31cae6dfbe"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("b364cfe7-d490-5d0e-bf06-27a3a0d23aee"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("c6274093-fa64-50c2-a49a-4903795f5f54"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("cd36f8b8-b49e-55c6-8879-b7fa5bf4941a"),
            column: "ExerciseType",
            value: "bodyweightLoaded");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("cfe7a4aa-fd09-5af8-8cca-1c92feb7b927"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("e218ff8a-a6d2-541d-babe-3b6fff7715d5"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.UpdateData(
            schema: "training",
            table: "exercises",
            keyColumn: "Id",
            keyValue: new Guid("f2d5f411-9fec-5ffb-b88e-2de4ad41939b"),
            column: "ExerciseType",
            value: "bodyweightOnly");

        migrationBuilder.AddCheckConstraint(
            name: "CK_exercises_type",
            schema: "training",
            table: "exercises",
            sql: "\"ExerciseType\" IN ('strength', 'bodyweightLoaded', 'bodyweightOnly', 'assisted')");
    }
}
