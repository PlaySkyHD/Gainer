using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddTreadmillActivityType : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddColumn<decimal>(
            name: "InclinePercent",
            schema: "training",
            table: "cardio_sessions",
            type: "numeric(3,1)",
            precision: 3,
            scale: 1,
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"ActivityType\" IN ('IndoorCycling', 'Running', 'Walking', 'Hiking', 'OutdoorCycling', 'Rowing', 'Elliptical', 'SkiErgometer', 'StairStepper', 'Treadmill')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_incline",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"InclinePercent\" IS NULL OR (\"ActivityType\" = 'Treadmill' AND \"InclinePercent\" >= 0 AND \"InclinePercent\" <= 30)");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_incline",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "InclinePercent",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"ActivityType\" IN ('IndoorCycling', 'Running', 'Walking', 'Hiking', 'OutdoorCycling', 'Rowing', 'Elliptical', 'SkiErgometer', 'StairStepper')");
    }
}
