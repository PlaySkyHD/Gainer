using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class ShareLinksWeekMonth : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_kind",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_meals",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links");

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
            name: "CK_share_links_period",
            schema: "tracking",
            table: "share_links",
            sql: "(\"Kind\" <> 'Week' OR extract(isodow FROM \"LocalDate\") = 1) AND (\"Kind\" <> 'Month' OR extract(day FROM \"LocalDate\") = 1)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links",
            sql: "(\"Kind\" = 'Workout' AND \"WorkoutId\" IS NOT NULL AND \"LocalDate\" IS NULL) OR (\"Kind\" IN ('Day', 'Week', 'Month') AND \"LocalDate\" IS NOT NULL AND \"WorkoutId\" IS NULL)");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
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
            name: "CK_share_links_period",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_kind",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_meals",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" = 'Day' OR NOT \"IncludeMeals\"");

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_target",
            schema: "tracking",
            table: "share_links",
            sql: "(\"Kind\" = 'Workout' AND \"WorkoutId\" IS NOT NULL AND \"LocalDate\" IS NULL) OR (\"Kind\" = 'Day' AND \"LocalDate\" IS NOT NULL AND \"WorkoutId\" IS NULL)");
    }
}
