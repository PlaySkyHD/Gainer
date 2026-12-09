using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddCardioBlocks : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "training_plan_cardio_blocks",
            schema: "training",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                PlanId = table.Column<Guid>(type: "uuid", nullable: false),
                Position = table.Column<int>(type: "integer", nullable: false),
                Placement = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                Kind = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                ActivityType = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                TargetMinutes = table.Column<int>(type: "integer", nullable: false),
                Intensity = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: true),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_training_plan_cardio_blocks", x => x.Id);
                table.CheckConstraint("CK_training_plan_cardio_blocks_kind", "\"Kind\" IN ('warmup', 'cooldown', 'standalone')");
                table.CheckConstraint("CK_training_plan_cardio_blocks_minutes", "\"TargetMinutes\" BETWEEN 1 AND 180");
                table.CheckConstraint("CK_training_plan_cardio_blocks_placement", "\"Placement\" IN ('before', 'after')");
                table.CheckConstraint("CK_training_plan_cardio_blocks_position", "\"Position\" >= 0");
                table.ForeignKey(
                    name: "FK_training_plan_cardio_blocks_training_plans_UserId_PlanId",
                    columns: x => new { x.UserId, x.PlanId },
                    principalSchema: "training",
                    principalTable: "training_plans",
                    principalColumns: new[] { "UserId", "Id" },
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_training_plan_cardio_blocks_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "workout_cardio_blocks",
            schema: "training",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                WorkoutId = table.Column<Guid>(type: "uuid", nullable: false),
                Position = table.Column<int>(type: "integer", nullable: false),
                Placement = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                Kind = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                ActivityType = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                TargetMinutes = table.Column<int>(type: "integer", nullable: false),
                Intensity = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: true),
                Completed = table.Column<bool>(type: "boolean", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_workout_cardio_blocks", x => x.Id);
                table.CheckConstraint("CK_workout_cardio_blocks_kind", "\"Kind\" IN ('warmup', 'cooldown', 'standalone')");
                table.CheckConstraint("CK_workout_cardio_blocks_minutes", "\"TargetMinutes\" BETWEEN 1 AND 180");
                table.CheckConstraint("CK_workout_cardio_blocks_placement", "\"Placement\" IN ('before', 'after')");
                table.CheckConstraint("CK_workout_cardio_blocks_position", "\"Position\" >= 0");
                table.ForeignKey(
                    name: "FK_workout_cardio_blocks_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_workout_cardio_blocks_workouts_UserId_WorkoutId",
                    columns: x => new { x.UserId, x.WorkoutId },
                    principalSchema: "training",
                    principalTable: "workouts",
                    principalColumns: new[] { "UserId", "Id" },
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_training_plan_cardio_blocks_PlanId_Position",
            schema: "training",
            table: "training_plan_cardio_blocks",
            columns: new[] { "PlanId", "Position" },
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_training_plan_cardio_blocks_UserId_PlanId",
            schema: "training",
            table: "training_plan_cardio_blocks",
            columns: new[] { "UserId", "PlanId" });

        migrationBuilder.CreateIndex(
            name: "IX_workout_cardio_blocks_UserId_WorkoutId",
            schema: "training",
            table: "workout_cardio_blocks",
            columns: new[] { "UserId", "WorkoutId" });

        migrationBuilder.CreateIndex(
            name: "IX_workout_cardio_blocks_WorkoutId_Position",
            schema: "training",
            table: "workout_cardio_blocks",
            columns: new[] { "WorkoutId", "Position" },
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "training_plan_cardio_blocks",
            schema: "training");

        migrationBuilder.DropTable(
            name: "workout_cardio_blocks",
            schema: "training");
    }
}
