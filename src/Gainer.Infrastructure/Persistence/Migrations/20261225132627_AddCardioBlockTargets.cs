using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddCardioBlockTargets : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<Guid>(
            name: "PlanCardioBlockId",
            schema: "training",
            table: "workout_cardio_blocks",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "Target",
            schema: "training",
            table: "workout_cardio_blocks",
            type: "jsonb",
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "Target",
            schema: "training",
            table: "training_plan_cardio_blocks",
            type: "jsonb",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "CardioBlockId",
            schema: "training",
            table: "cardio_sessions",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<Guid>(
            name: "CompletedPlanId",
            schema: "training",
            table: "cardio_sessions",
            type: "uuid",
            nullable: true);

        migrationBuilder.CreateIndex(
            name: "IX_cardio_sessions_UserId_CardioBlockId",
            schema: "training",
            table: "cardio_sessions",
            columns: new[] { "UserId", "CardioBlockId" },
            filter: "\"CardioBlockId\" IS NOT NULL");

        migrationBuilder.CreateIndex(
            name: "IX_cardio_sessions_UserId_CompletedPlanId",
            schema: "training",
            table: "cardio_sessions",
            columns: new[] { "UserId", "CompletedPlanId" },
            filter: "\"CompletedPlanId\" IS NOT NULL");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropIndex(
            name: "IX_cardio_sessions_UserId_CardioBlockId",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropIndex(
            name: "IX_cardio_sessions_UserId_CompletedPlanId",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "PlanCardioBlockId",
            schema: "training",
            table: "workout_cardio_blocks");

        migrationBuilder.DropColumn(
            name: "Target",
            schema: "training",
            table: "workout_cardio_blocks");

        migrationBuilder.DropColumn(
            name: "Target",
            schema: "training",
            table: "training_plan_cardio_blocks");

        migrationBuilder.DropColumn(
            name: "CardioBlockId",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "CompletedPlanId",
            schema: "training",
            table: "cardio_sessions");
    }
}
