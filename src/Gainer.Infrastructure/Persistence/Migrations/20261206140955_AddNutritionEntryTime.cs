using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddNutritionEntryTime : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<TimeOnly>(
            name: "LocalTime",
            schema: "tracking",
            table: "nutrition_entries",
            type: "time without time zone",
            nullable: true);

        // Existing entries get the default time of their meal, the same table as NutritionMealTimes.Default.
        migrationBuilder.Sql(
            """
            UPDATE tracking.nutrition_entries
            SET "LocalTime" = CASE "Meal"
                WHEN 'Breakfast' THEN TIME '08:00'
                WHEN 'Lunch' THEN TIME '12:00'
                WHEN 'Dinner' THEN TIME '19:00'
                ELSE TIME '15:00'
            END;
            """);

        migrationBuilder.AlterColumn<TimeOnly>(
            name: "LocalTime",
            schema: "tracking",
            table: "nutrition_entries",
            type: "time without time zone",
            nullable: false,
            oldClrType: typeof(TimeOnly),
            oldType: "time without time zone",
            oldNullable: true);

        // Devices hold the days without times. One server-side batch per day the feed already delivered, with the
        // newest snapshot of the current day version plus the times, makes them pull the days again. The day
        // version stays, so waiting app changes on that base version do not conflict. Every existing entry now has
        // its meal's default time, so the snapshot entries take it from their meal.
        migrationBuilder.Sql(
            """
            CREATE TEMP TABLE nutrition_time_feed AS
            SELECT
                latest."UserId",
                latest."ResourceId",
                latest."ResourceVersion",
                gen_random_uuid() AS "BatchId",
                state."CurrentRevision" + row_number() OVER (
                    PARTITION BY latest."UserId" ORDER BY day."LocalDate", day."Id") AS "Revision",
                jsonb_set(latest."SnapshotJson", '{entries}', (
                    SELECT coalesce(jsonb_agg(entry.value || jsonb_build_object('localTime', CASE entry.value ->> 'meal'
                        WHEN 'Breakfast' THEN '08:00'
                        WHEN 'Lunch' THEN '12:00'
                        WHEN 'Dinner' THEN '19:00'
                        ELSE '15:00'
                    END) ORDER BY entry.position), '[]'::jsonb)
                    FROM jsonb_array_elements(latest."SnapshotJson" -> 'entries')
                        WITH ORDINALITY AS entry(value, position))) AS "SnapshotJson"
            FROM (
                SELECT DISTINCT ON (item."UserId", item."ResourceId")
                    item."UserId", item."ResourceId", item."ResourceVersion", item."SnapshotJson"
                FROM sync.change_items AS item
                JOIN sync.change_batches AS batch ON batch."Id" = item."BatchId"
                WHERE item."ResourceType" = 'NutritionDay'
                ORDER BY item."UserId", item."ResourceId", batch."Revision" DESC, item."Position" DESC
            ) AS latest
            JOIN tracking.nutrition_days AS day
                ON day."UserId" = latest."UserId"
                AND day."Id" = latest."ResourceId"
                AND day."Version" = latest."ResourceVersion"
            JOIN sync.user_state AS state ON state."UserId" = latest."UserId"
            WHERE latest."SnapshotJson" IS NOT NULL
                AND jsonb_typeof(latest."SnapshotJson" -> 'entries') = 'array';

            INSERT INTO sync.change_batches ("Id", "UserId", "Revision", "MutationId", "CreatedAtUtc")
            SELECT "BatchId", "UserId", "Revision", NULL, now()
            FROM nutrition_time_feed;

            INSERT INTO sync.change_items (
                "Id", "UserId", "BatchId", "Position", "ResourceType", "ResourceId", "ResourceVersion",
                "IsTombstone", "SnapshotJson")
            SELECT gen_random_uuid(), "UserId", "BatchId", 0, 'NutritionDay', "ResourceId", "ResourceVersion",
                FALSE, "SnapshotJson"
            FROM nutrition_time_feed;

            UPDATE sync.user_state AS state
            SET "CurrentRevision" = feed."Revision",
                "Version" = state."Version" + 1,
                "UpdatedAtUtc" = now()
            FROM (
                SELECT "UserId", max("Revision") AS "Revision"
                FROM nutrition_time_feed
                GROUP BY "UserId"
            ) AS feed
            WHERE state."UserId" = feed."UserId";

            DROP TABLE nutrition_time_feed;
            """);

        migrationBuilder.AddCheckConstraint(
            name: "CK_nutrition_entries_local_time",
            schema: "tracking",
            table: "nutrition_entries",
            sql: "extract(second from \"LocalTime\") = 0");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_nutrition_entries_local_time",
            schema: "tracking",
            table: "nutrition_entries");

        migrationBuilder.DropColumn(
            name: "LocalTime",
            schema: "tracking",
            table: "nutrition_entries");
    }
}
