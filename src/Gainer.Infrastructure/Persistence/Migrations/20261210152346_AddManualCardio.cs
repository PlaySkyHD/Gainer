using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddManualCardio : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_source",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddColumn<int>(
            name: "AverageHeartRateBpm",
            schema: "training",
            table: "cardio_sessions",
            type: "integer",
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_average_heart_rate",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"AverageHeartRateBpm\" IS NULL OR \"AverageHeartRateBpm\" BETWEEN 25 AND 250");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_source",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"Source\" IS NULL OR \"Source\" IN ('healthKit', 'manual')");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_average_heart_rate",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_source",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "AverageHeartRateBpm",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_source",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"Source\" IS NULL OR \"Source\" IN ('healthKit')");
    }
}
