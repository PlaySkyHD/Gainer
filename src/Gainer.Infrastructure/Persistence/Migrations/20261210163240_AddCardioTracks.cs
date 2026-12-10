using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddCardioTracks : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddColumn<string>(
            name: "BestEfforts",
            schema: "training",
            table: "cardio_sessions",
            type: "jsonb",
            nullable: true);

        migrationBuilder.AddColumn<int>(
            name: "ElevationGainM",
            schema: "training",
            table: "cardio_sessions",
            type: "integer",
            nullable: true);

        migrationBuilder.AddColumn<int>(
            name: "ElevationLossM",
            schema: "training",
            table: "cardio_sessions",
            type: "integer",
            nullable: true);

        migrationBuilder.AddColumn<string>(
            name: "Splits",
            schema: "training",
            table: "cardio_sessions",
            type: "jsonb",
            nullable: true);

        migrationBuilder.AddColumn<bool>(
            name: "TrackRecorded",
            schema: "training",
            table: "cardio_sessions",
            type: "boolean",
            nullable: false,
            defaultValue: false);

        migrationBuilder.CreateTable(
            name: "cardio_tracks",
            schema: "training",
            columns: table => new
            {
                SessionId = table.Column<Guid>(type: "uuid", nullable: false),
                OffsetsMs = table.Column<int[]>(type: "integer[]", nullable: false),
                LatitudesE6 = table.Column<int[]>(type: "integer[]", nullable: false),
                LongitudesE6 = table.Column<int[]>(type: "integer[]", nullable: false),
                AltitudesDm = table.Column<int?[]>(type: "integer[]", nullable: true),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_cardio_tracks", x => x.SessionId);
                table.CheckConstraint("CK_cardio_tracks_points", "cardinality(\"OffsetsMs\") BETWEEN 1 AND 15000 AND cardinality(\"LatitudesE6\") = cardinality(\"OffsetsMs\") AND cardinality(\"LongitudesE6\") = cardinality(\"OffsetsMs\") AND (\"AltitudesDm\" IS NULL OR cardinality(\"AltitudesDm\") = cardinality(\"OffsetsMs\"))");
                table.ForeignKey(
                    name: "FK_cardio_tracks_cardio_sessions_UserId_SessionId",
                    columns: x => new { x.UserId, x.SessionId },
                    principalSchema: "training",
                    principalTable: "cardio_sessions",
                    principalColumns: new[] { "UserId", "Id" },
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_cardio_tracks_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"ActivityType\" IN ('IndoorCycling', 'Running', 'Walking', 'Hiking', 'OutdoorCycling', 'Rowing', 'Elliptical', 'SkiErgometer', 'StairStepper')");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_elevation",
            schema: "training",
            table: "cardio_sessions",
            sql: "(\"ElevationGainM\" IS NULL OR \"ElevationGainM\" BETWEEN 0 AND 20000) AND (\"ElevationLossM\" IS NULL OR \"ElevationLossM\" BETWEEN 0 AND 20000)");

        migrationBuilder.CreateIndex(
            name: "IX_cardio_tracks_UserId_SessionId",
            schema: "training",
            table: "cardio_tracks",
            columns: new[] { "UserId", "SessionId" });
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "cardio_tracks",
            schema: "training");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropCheckConstraint(
            name: "CK_cardio_sessions_elevation",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "BestEfforts",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "ElevationGainM",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "ElevationLossM",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "Splits",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.DropColumn(
            name: "TrackRecorded",
            schema: "training",
            table: "cardio_sessions");

        migrationBuilder.AddCheckConstraint(
            name: "CK_cardio_sessions_activity_type",
            schema: "training",
            table: "cardio_sessions",
            sql: "\"ActivityType\" IN ('IndoorCycling', 'Running', 'Walking', 'Rowing', 'Elliptical', 'SkiErgometer', 'StairStepper')");
    }
}
