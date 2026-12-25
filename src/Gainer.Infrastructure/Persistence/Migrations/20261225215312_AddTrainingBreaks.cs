using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddTrainingBreaks : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "training_schedule_breaks",
            schema: "training",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                ScheduleId = table.Column<Guid>(type: "uuid", nullable: false),
                FromDate = table.Column<DateOnly>(type: "date", nullable: false),
                ThroughDate = table.Column<DateOnly>(type: "date", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_training_schedule_breaks", x => x.Id);
                table.CheckConstraint("CK_training_schedule_breaks_period", "\"ThroughDate\" >= \"FromDate\"");
                table.ForeignKey(
                    name: "FK_training_schedule_breaks_training_schedules_ScheduleId",
                    column: x => x.ScheduleId,
                    principalSchema: "training",
                    principalTable: "training_schedules",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_training_schedule_breaks_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "training_schedule_goal_periods",
            schema: "training",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                ScheduleId = table.Column<Guid>(type: "uuid", nullable: false),
                ThroughWeek = table.Column<DateOnly>(type: "date", nullable: false),
                Goal = table.Column<int>(type: "integer", nullable: true),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_training_schedule_goal_periods", x => x.Id);
                table.CheckConstraint("CK_training_schedule_goal_periods_goal", "\"Goal\" IS NULL OR \"Goal\" BETWEEN 1 AND 7");
                table.ForeignKey(
                    name: "FK_training_schedule_goal_periods_training_schedules_ScheduleId",
                    column: x => x.ScheduleId,
                    principalSchema: "training",
                    principalTable: "training_schedules",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_training_schedule_goal_periods_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_training_schedule_breaks_ScheduleId_FromDate",
            schema: "training",
            table: "training_schedule_breaks",
            columns: new[] { "ScheduleId", "FromDate" },
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_training_schedule_breaks_UserId_ScheduleId",
            schema: "training",
            table: "training_schedule_breaks",
            columns: new[] { "UserId", "ScheduleId" });

        migrationBuilder.CreateIndex(
            name: "IX_training_schedule_goal_periods_ScheduleId_ThroughWeek",
            schema: "training",
            table: "training_schedule_goal_periods",
            columns: new[] { "ScheduleId", "ThroughWeek" },
            unique: true);

        migrationBuilder.CreateIndex(
            name: "IX_training_schedule_goal_periods_UserId_ScheduleId",
            schema: "training",
            table: "training_schedule_goal_periods",
            columns: new[] { "UserId", "ScheduleId" });
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "training_schedule_breaks",
            schema: "training");

        migrationBuilder.DropTable(
            name: "training_schedule_goal_periods",
            schema: "training");
    }
}
