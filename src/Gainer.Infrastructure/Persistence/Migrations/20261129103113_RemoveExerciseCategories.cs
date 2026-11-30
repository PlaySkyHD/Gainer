using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

#pragma warning disable CA1814 // Prefer jagged arrays over multidimensional

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class RemoveExerciseCategories : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        // Change history and idempotency receipts of the removed categories, as in AddTrainingSchedule: clients
        // reject unknown resource types in the pull feed and replays could not map the removed kind. Category
        // batches only ever held category changes, so no other change is lost.
        migrationBuilder.Sql(
            """
            DELETE FROM sync.change_batches
            WHERE "Id" IN (
                SELECT "BatchId" FROM sync.change_items
                WHERE "ResourceType" = 'ExerciseCategory');
            """);
        migrationBuilder.Sql(
            """
            DELETE FROM sync.processed_mutations
            WHERE jsonb_path_exists("ResultJson", '$.changes[*] ? (@.resourceType == "ExerciseCategory")');
            """);

        // Custom exercise snapshots keep their history but lose the category ids, so the feed, receipts and the
        // account export match protocol 5.
        migrationBuilder.Sql(
            """
            UPDATE sync.change_items
            SET "SnapshotJson" = "SnapshotJson" #- '{values,categoryIds}'
            WHERE "ResourceType" = 'CustomExercise'
              AND jsonb_path_exists("SnapshotJson", '$.values.categoryIds');
            """);
        migrationBuilder.Sql(
            """
            UPDATE sync.processed_mutations AS receipt
            SET "ResultJson" = jsonb_set(receipt."ResultJson", '{changes}', (
                SELECT jsonb_agg(item.change #- '{snapshot,values,categoryIds}' ORDER BY item.position)
                FROM jsonb_array_elements(receipt."ResultJson" -> 'changes')
                    WITH ORDINALITY AS item(change, position)))
            WHERE jsonb_path_exists(receipt."ResultJson", '$.changes[*].snapshot.values.categoryIds');
            """);

        migrationBuilder.DropTable(
            name: "exercise_category_assignments",
            schema: "training");

        migrationBuilder.DropTable(
            name: "exercise_categories",
            schema: "training");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "exercise_categories",
            schema: "training",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                CatalogVersion = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: true),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                IsArchived = table.Column<bool>(type: "boolean", nullable: false),
                Name = table.Column<string>(type: "character varying(80)", maxLength: 80, nullable: false),
                OwnerUserId = table.Column<Guid>(type: "uuid", nullable: true),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_exercise_categories", x => x.Id);
                table.CheckConstraint("CK_exercise_categories_catalog_ownership", "(\"OwnerUserId\" IS NULL AND \"CatalogVersion\" IS NOT NULL AND \"IsArchived\" = FALSE) OR (\"OwnerUserId\" IS NOT NULL AND \"CatalogVersion\" IS NULL)");
                table.CheckConstraint("CK_exercise_categories_name", "length(trim(\"Name\")) > 0");
                table.ForeignKey(
                    name: "FK_exercise_categories_users_OwnerUserId",
                    column: x => x.OwnerUserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "exercise_category_assignments",
            schema: "training",
            columns: table => new
            {
                ExerciseId = table.Column<Guid>(type: "uuid", nullable: false),
                CategoryId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_exercise_category_assignments", x => new { x.ExerciseId, x.CategoryId });
                table.ForeignKey(
                    name: "FK_exercise_category_assignments_exercise_categories_CategoryId",
                    column: x => x.CategoryId,
                    principalSchema: "training",
                    principalTable: "exercise_categories",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Restrict);
                table.ForeignKey(
                    name: "FK_exercise_category_assignments_exercises_ExerciseId",
                    column: x => x.ExerciseId,
                    principalSchema: "training",
                    principalTable: "exercises",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.InsertData(
            schema: "training",
            table: "exercise_categories",
            columns: new[] { "Id", "CatalogVersion", "CreatedAtUtc", "IsArchived", "Name", "OwnerUserId", "UpdatedAtUtc", "Version" },
            values: new object[,]
            {
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Rücken", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("2a147135-db68-4768-84b1-e10f270fc7a5"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Ganzkörper", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("396b4f80-26de-4c59-aff0-b7eb6d938e4f"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Waden", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Gesäß", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Beine", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("6dbe2f85-1e9d-5728-815a-4cf5e97055b1"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Unterarme", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Trizeps", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Schultern", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Bizeps", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Brust", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), "2026.11.1", new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), false, "Bauch", null, new DateTime(2026, 10, 17, 0, 0, 0, 0, DateTimeKind.Utc), 1L }
            });

        migrationBuilder.InsertData(
            schema: "training",
            table: "exercise_category_assignments",
            columns: new[] { "CategoryId", "ExerciseId" },
            values: new object[,]
            {
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("0159d8e1-ec7a-527a-9887-5cb4f70b1c83") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("0159d8e1-ec7a-527a-9887-5cb4f70b1c83") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("03080ed4-c8ff-564a-b2cd-76abbd85543e") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("05243d54-7f56-59b6-a901-76abb7272c44") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("05243d54-7f56-59b6-a901-76abb7272c44") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("07859f08-0fa6-5da4-882f-f5db0a7c310d") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("07859f08-0fa6-5da4-882f-f5db0a7c310d") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("086f9bcf-5f98-5a17-b2a4-a90ac5636c5f") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("0bd909a0-6d57-5b36-bebe-38a3461356bb") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("0e371e65-35fe-5bbe-b5f4-b926844b57ef") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("0f45fbc5-d727-586d-b1b2-b035750eb14a") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("10e59c06-7d69-5c46-82e1-6ccc7abc94d4") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("124e12b4-9377-5c00-89d5-e2f3ad4affe0") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("124e12b4-9377-5c00-89d5-e2f3ad4affe0") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("12db891f-8392-5c1c-a58c-8c7ec6a7f524") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("173d2d47-c8a1-5967-8f5b-88de90a30659") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("173d2d47-c8a1-5967-8f5b-88de90a30659") },
                { new Guid("396b4f80-26de-4c59-aff0-b7eb6d938e4f"), new Guid("1e1bfeca-1578-5879-b3b3-1e605d2d2ef2") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("2275dcf2-eea6-5e3c-aab9-2dcbe8921f12") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("229a8cc8-c04f-56c5-a2f3-6553b8e8d7e3") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("236f46fc-a6a9-58c0-835a-6fe98a944ec4") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("25af3a6e-1c74-5047-96c3-00d852283daa") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("25af3a6e-1c74-5047-96c3-00d852283daa") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("28d6db67-f2d0-5e15-a63b-759fc96e01cb") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("29cc1745-868d-5339-9c2f-38b8efa2cfaa") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("2affd637-a6a2-577f-809a-11bd7162ca66") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("2b8f7aee-2d29-4d6e-8dc8-d5b39bff5f9d") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("2b8f7aee-2d29-4d6e-8dc8-d5b39bff5f9d") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("2d3197eb-0518-5851-b49e-b8f81a60665e") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("2e855905-c74d-5971-96ff-1dadfc819714") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("39c2b212-ad72-55f0-b6e4-030c369508cd") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("3aca6eb8-0d2b-564c-80db-e1a67d0917f1") },
                { new Guid("2a147135-db68-4768-84b1-e10f270fc7a5"), new Guid("3aca6eb8-0d2b-564c-80db-e1a67d0917f1") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("3aca6eb8-0d2b-564c-80db-e1a67d0917f1") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("3aca6eb8-0d2b-564c-80db-e1a67d0917f1") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("42ce4803-05e3-5f07-92b6-326c9aa95658") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("42ce4803-05e3-5f07-92b6-326c9aa95658") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("44c0cd21-56dd-5f2f-bf59-35bc94f3e063") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("44d234a4-34e6-5b2d-95eb-a71bff470668") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("45659e6e-0a11-5297-b807-50efe2f621ba") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("45da1d33-f437-5704-a7c9-0c171ee6f569") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("45da1d33-f437-5704-a7c9-0c171ee6f569") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("4abccd2a-994c-5e49-afc0-9c953554a51e") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("4ec1e1c8-e2c9-56ac-bec1-4ba0936f6a97") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("53bb5413-c0c8-5031-b63e-f7cd672f328e") },
                { new Guid("2a147135-db68-4768-84b1-e10f270fc7a5"), new Guid("54522c07-9525-59f5-abea-c989f0abfe92") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("54522c07-9525-59f5-abea-c989f0abfe92") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("54522c07-9525-59f5-abea-c989f0abfe92") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("5f1f95c5-724c-5ff5-9778-a0d901138e25") },
                { new Guid("2a147135-db68-4768-84b1-e10f270fc7a5"), new Guid("5f1f95c5-724c-5ff5-9778-a0d901138e25") },
                { new Guid("6dbe2f85-1e9d-5728-815a-4cf5e97055b1"), new Guid("5f1f95c5-724c-5ff5-9778-a0d901138e25") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("5f259881-118c-52cc-980c-5405130adc79") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("5f8e9f25-aa1a-5fc7-b9c3-f7774df7373a") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("60ffef06-d690-5441-917d-7ae3d7f09a9c") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("641a2f34-5596-5101-9cd9-19c7c471fb10") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("65c2005c-8285-5963-978e-e3fbb5cb5105") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("66f8d486-cedf-54ee-8154-6b295371d2f7") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("679b0f26-ac2b-4dc8-bb45-4121b2d3b8e6") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("679b0f26-ac2b-4dc8-bb45-4121b2d3b8e6") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("679b4d2b-8bdb-5c11-9cc0-a8205ed0fdfb") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("679b4d2b-8bdb-5c11-9cc0-a8205ed0fdfb") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("6ac80f9a-8219-5f58-91e1-005c93c419b7") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("6ac80f9a-8219-5f58-91e1-005c93c419b7") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("6bca7c42-b716-5990-bd5a-a364ac0ccb93") },
                { new Guid("396b4f80-26de-4c59-aff0-b7eb6d938e4f"), new Guid("6effd19e-2690-55e4-8f7a-9000525295b4") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("70a2ddbc-6995-5679-9ea3-25132a51e778") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("70a2ddbc-6995-5679-9ea3-25132a51e778") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("71f9157f-2cec-5517-a910-a3a8c6d82f07") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("71f9157f-2cec-5517-a910-a3a8c6d82f07") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("74a1130e-6980-52f1-8381-aba08116edf2") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("74cac498-ac7c-5ec7-ae15-cedbaaa349a8") },
                { new Guid("396b4f80-26de-4c59-aff0-b7eb6d938e4f"), new Guid("77fa1c52-ae8a-5dee-81bf-6ee8730e5a6b") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("7c4c128e-d0d5-5ed5-85f3-4eb927e51ca1") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("7cfea19e-86df-5075-a090-9a6463ec7b19") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("7cfea19e-86df-5075-a090-9a6463ec7b19") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("7e364c6d-572f-5b03-a4c1-b962b8c84138") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("85c4145d-e045-5153-a18a-1934d16ad4de") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("8a0227e3-674f-5423-9c80-a2a489fb0296") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("8cd645c2-6cad-54e9-adc7-96b85efbbbea") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("9226da76-685c-5f7d-9401-656478d870c1") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("94d5b795-73fc-5442-bef7-3e862e49fd38") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("986c4b0b-a86e-5a91-88bd-31c12295de92") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("989e913f-217a-5888-a862-99534b7fc991") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("989e913f-217a-5888-a862-99534b7fc991") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("9a23aa0d-a43b-5d10-a25e-b22db398578e") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("9f814341-7b1e-5432-8829-f614d124e1c9") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("9fa92a8b-4100-5091-83d7-263f0b8d8c7c") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("9fa92a8b-4100-5091-83d7-263f0b8d8c7c") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("a58cd97f-0716-5e81-8f90-1e04fb8bbc8f") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("a83bab61-2249-5820-921d-772b161cd3c6") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("aa3a48cb-b062-5c1f-9897-98d942edbc7d") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("ad879102-4b1e-50b6-882a-d3dcf69d1d7c") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("b15c581a-cc26-517a-b30c-1c5ca6a896fa") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("b15c581a-cc26-517a-b30c-1c5ca6a896fa") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("b33d40e4-e84e-5317-83e2-9df3ddb6bc4d") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("bab9f487-2071-5e56-a7b6-14b0e3f3feda") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("bc15eeae-3bb8-57d8-b24c-12e57c1532f6") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("c4731fdc-153b-5430-baf7-9ce7d0492ff1") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("c5c78e54-fa76-5877-8f32-a792e08ff84c") },
                { new Guid("6dbe2f85-1e9d-5728-815a-4cf5e97055b1"), new Guid("c6246a04-69af-5895-8cc6-1380ebbe4e6a") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("c6246a04-69af-5895-8cc6-1380ebbe4e6a") },
                { new Guid("6dbe2f85-1e9d-5728-815a-4cf5e97055b1"), new Guid("c67400a6-ca5b-5e56-b067-411c73b5864d") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("c67400a6-ca5b-5e56-b067-411c73b5864d") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("c6fb4053-2f69-597f-890e-e7bd58444a3e") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("cdcf9968-ebe5-5dd9-880b-6ef2170dab9f") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("cdcf9968-ebe5-5dd9-880b-6ef2170dab9f") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("cffa8d75-7e82-5e0d-aa44-86e586eff8d7") },
                { new Guid("2a147135-db68-4768-84b1-e10f270fc7a5"), new Guid("cffa8d75-7e82-5e0d-aa44-86e586eff8d7") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("cffa8d75-7e82-5e0d-aa44-86e586eff8d7") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("cffa8d75-7e82-5e0d-aa44-86e586eff8d7") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("d2a89607-77c8-544a-bb53-b7475fa50000") },
                { new Guid("6dbe2f85-1e9d-5728-815a-4cf5e97055b1"), new Guid("d426fa1e-541f-5549-8478-8f8bbc5fe055") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("d77c1429-d22e-531e-aa71-5fe353742448") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("d89adbcc-66d4-5679-9eea-df9f7f612ddf") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("d93ac4fe-bc50-5a04-adbc-3ce7284d25c8") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("dabb98cb-24ec-5323-bb22-ee5832da9aa2") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("dd9d3216-abc9-5567-9915-5e0b465b1add") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("e12aacd1-5a12-53fe-9e2a-703c0225fb2b") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("e218ff8a-a6d2-541d-babe-3b6fff7715d5") },
                { new Guid("74d2162c-349e-4845-b808-da9339b9d497"), new Guid("e3a5fafb-04dc-5aa1-bd08-c2e0dc432f21") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("e3a5fafb-04dc-5aa1-bd08-c2e0dc432f21") },
                { new Guid("d1e68f73-aa3b-4950-996b-1cc0d2076868"), new Guid("e541f4f6-04fb-57d9-92b7-56a2f6ba7a1b") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("e57a1210-e482-5bca-9a45-f8cddd6474e3") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("ee3ed3aa-e22f-56e3-b307-2f8b824fc78b") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("ee3ed3aa-e22f-56e3-b307-2f8b824fc78b") },
                { new Guid("2a147135-db68-4768-84b1-e10f270fc7a5"), new Guid("efcfc194-539c-59d2-be2b-67a011d37082") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("efcfc194-539c-59d2-be2b-67a011d37082") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("efcfc194-539c-59d2-be2b-67a011d37082") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("efcfc194-539c-59d2-be2b-67a011d37082") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("f0557f25-9c72-5c55-9e4e-b14bf71cf669") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("f061fbb1-0ccb-549c-be30-9ef995a1aebf") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("f4057df2-d82e-5aff-a826-9428a7ffcdd2") },
                { new Guid("9a77eeda-816d-41c1-be71-b911d8055e67"), new Guid("f4bdfb0d-3874-5979-a5b4-b36db09facf1") },
                { new Guid("2a147135-db68-4768-84b1-e10f270fc7a5"), new Guid("f5a3b22d-e4e8-5252-b19a-f80b22c48929") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("f5a3b22d-e4e8-5252-b19a-f80b22c48929") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("f5a3b22d-e4e8-5252-b19a-f80b22c48929") },
                { new Guid("875b1842-01c7-476a-8b7f-ca9637ad4cd8"), new Guid("f5a3b22d-e4e8-5252-b19a-f80b22c48929") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("f6a0e7a5-efdb-532c-9c7e-77754dfb329f") },
                { new Guid("5bd0bcb1-25d6-4d9d-b132-4c202f126418"), new Guid("f7859df9-614c-5a43-8d34-c6b87f7f30ee") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("f7859df9-614c-5a43-8d34-c6b87f7f30ee") },
                { new Guid("092c9ade-1948-412b-927c-7daea71fb381"), new Guid("f7939d2f-d3d2-5636-9c97-07512964e64a") },
                { new Guid("6272a453-0cdc-4bae-90db-e299fca34817"), new Guid("fa4b8b08-f7ad-59f3-b0a1-c789f19be41f") },
                { new Guid("a0bc5a82-56ad-4ce4-96ab-968a253c21d2"), new Guid("fef86868-838e-58c6-a86e-bf594af3611c") }
            });

        migrationBuilder.CreateIndex(
            name: "IX_exercise_categories_OwnerUserId_Name",
            schema: "training",
            table: "exercise_categories",
            columns: new[] { "OwnerUserId", "Name" });

        migrationBuilder.CreateIndex(
            name: "IX_exercise_category_assignments_CategoryId",
            schema: "training",
            table: "exercise_category_assignments",
            column: "CategoryId");
    }
}
