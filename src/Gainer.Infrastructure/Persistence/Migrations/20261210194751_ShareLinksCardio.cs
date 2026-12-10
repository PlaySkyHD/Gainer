using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class ShareLinksCardio : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_heart_rate",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_kind",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_meals",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_notes",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.AddColumn<Guid>(
            name: "CardioSessionId",
            schema: "tracking",
            table: "share_links",
            type: "uuid",
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_body_weight",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" <> 'Cardio' OR NOT \"IncludeBodyWeight\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_heart_rate",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day', 'Cardio') OR NOT \"IncludeHeartRate\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_kind",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day', 'Week', 'Month', 'Cardio')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_meals",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" NOT IN ('Workout', 'Cardio') OR NOT \"IncludeMeals\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_notes",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day', 'Cardio') OR NOT \"IncludeNotes\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links",
            sql: "(\"Kind\" = 'Workout' AND \"WorkoutId\" IS NOT NULL AND \"LocalDate\" IS NULL AND \"CardioSessionId\" IS NULL) OR (\"Kind\" IN ('Day', 'Week', 'Month') AND \"LocalDate\" IS NOT NULL AND \"WorkoutId\" IS NULL AND \"CardioSessionId\" IS NULL) OR (\"Kind\" = 'Cardio' AND \"CardioSessionId\" IS NOT NULL AND \"WorkoutId\" IS NULL AND \"LocalDate\" IS NULL)");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_body_weight",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_heart_rate",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_kind",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_meals",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_notes",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropColumn(
            name: "CardioSessionId",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_heart_rate",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day') OR NOT \"IncludeHeartRate\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_kind",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day', 'Week', 'Month')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_meals",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" <> 'Workout' OR NOT \"IncludeMeals\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_notes",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day') OR NOT \"IncludeNotes\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links",
            sql: "(\"Kind\" = 'Workout' AND \"WorkoutId\" IS NOT NULL AND \"LocalDate\" IS NULL) OR (\"Kind\" IN ('Day', 'Week', 'Month') AND \"LocalDate\" IS NOT NULL AND \"WorkoutId\" IS NULL)");
    }
}
