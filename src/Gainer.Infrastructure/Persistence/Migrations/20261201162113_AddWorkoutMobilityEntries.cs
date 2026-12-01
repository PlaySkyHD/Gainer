using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddWorkoutMobilityEntries : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "workout_mobility_entries",
            schema: "training",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                WorkoutId = table.Column<Guid>(type: "uuid", nullable: false),
                MobilityExerciseId = table.Column<Guid>(type: "uuid", nullable: false),
                Position = table.Column<int>(type: "integer", nullable: false),
                DurationSeconds = table.Column<int>(type: "integer", nullable: false),
                PerSide = table.Column<bool>(type: "boolean", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_workout_mobility_entries", x => x.Id);
                table.CheckConstraint("CK_workout_mobility_entries_duration", "\"DurationSeconds\" >= 5 AND \"DurationSeconds\" <= 1800");
                table.CheckConstraint("CK_workout_mobility_entries_position", "\"Position\" >= 0");
                table.ForeignKey(
                    name: "FK_workout_mobility_entries_mobility_exercises_MobilityExercis~",
                    column: x => x.MobilityExerciseId,
                    principalSchema: "training",
                    principalTable: "mobility_exercises",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Restrict);
                table.ForeignKey(
                    name: "FK_workout_mobility_entries_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_workout_mobility_entries_workouts_UserId_WorkoutId",
                    columns: x => new { x.UserId, x.WorkoutId },
                    principalSchema: "training",
                    principalTable: "workouts",
                    principalColumns: new[] { "UserId", "Id" },
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_workout_mobility_entries_MobilityExerciseId",
            schema: "training",
            table: "workout_mobility_entries",
            column: "MobilityExerciseId");

        migrationBuilder.CreateIndex(
            name: "IX_workout_mobility_entries_UserId_WorkoutId",
            schema: "training",
            table: "workout_mobility_entries",
            columns: new[] { "UserId", "WorkoutId" });

        migrationBuilder.CreateIndex(
            name: "IX_workout_mobility_entries_WorkoutId_Position",
            schema: "training",
            table: "workout_mobility_entries",
            columns: new[] { "WorkoutId", "Position" },
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "workout_mobility_entries",
            schema: "training");
    }
}
