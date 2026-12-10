using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class ShareLinksHeartRate : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<bool>(
            name: "IncludeHeartRate",
            schema: "tracking",
            table: "share_links",
            type: "boolean",
            nullable: false,
            defaultValue: false);

        migrationBuilder.AddCheckConstraint(
            name: "CK_share_links_heart_rate",
            schema: "tracking",
            table: "share_links",
            sql: "\"Kind\" IN ('Workout', 'Day') OR NOT \"IncludeHeartRate\"");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_share_links_heart_rate",
            schema: "tracking",
            table: "share_links");

        migrationBuilder.DropColumn(
            name: "IncludeHeartRate",
            schema: "tracking",
            table: "share_links");
    }
}
