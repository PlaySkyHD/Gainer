using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddSequenceTrainingSchedule : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_training_schedules_mode",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.AddColumn<Guid>(
            name: "NextPlanId",
            schema: "training",
            table: "training_schedules",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddColumn<DateTime>(
            name: "NextSetAtUtc",
            schema: "training",
            table: "training_schedules",
            type: "timestamp with time zone",
            nullable: true);

        migrationBuilder.AddColumn<int>(
            name: "WeeklyGoal",
            schema: "training",
            table: "training_schedules",
            type: "integer",
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_training_schedules_mode",
            schema: "training",
            table: "training_schedules",
            sql: "\"Mode\" IN ('cycle', 'weekly', 'sequence')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_training_schedules_next_plan",
            schema: "training",
            table: "training_schedules",
            sql: "(\"NextPlanId\" IS NULL) = (\"NextSetAtUtc\" IS NULL)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_training_schedules_sequence_fields",
            schema: "training",
            table: "training_schedules",
            sql: "(\"Mode\" = 'sequence') OR (\"NextPlanId\" IS NULL AND \"NextSetAtUtc\" IS NULL AND \"WeeklyGoal\" IS NULL)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_training_schedules_weekly_goal",
            schema: "training",
            table: "training_schedules",
            sql: "\"WeeklyGoal\" IS NULL OR \"WeeklyGoal\" BETWEEN 1 AND 7");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_training_schedules_mode",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.DropCheckConstraint(
            name: "CK_training_schedules_next_plan",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.DropCheckConstraint(
            name: "CK_training_schedules_sequence_fields",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.DropCheckConstraint(
            name: "CK_training_schedules_weekly_goal",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.DropColumn(
            name: "NextPlanId",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.DropColumn(
            name: "NextSetAtUtc",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.DropColumn(
            name: "WeeklyGoal",
            schema: "training",
            table: "training_schedules");

        migrationBuilder.AddCheckConstraint(
            name: "CK_training_schedules_mode",
            schema: "training",
            table: "training_schedules",
            sql: "\"Mode\" IN ('cycle', 'weekly')");
    }
}
