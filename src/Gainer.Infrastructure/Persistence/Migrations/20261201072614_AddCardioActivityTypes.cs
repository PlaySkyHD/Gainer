using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddCardioActivityTypes : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"ActivityType\" IN ('IndoorCycling', 'Running', 'Walking', 'Rowing', 'Elliptical', 'SkiErgometer', 'StairStepper')");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"ActivityType\" IN ('IndoorCycling')");
    }
}
