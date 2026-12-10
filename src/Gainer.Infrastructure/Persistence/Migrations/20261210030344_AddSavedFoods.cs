using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddSavedFoods : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "saved_foods",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                Origin = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                SourceProvider = table.Column<string>(type: "character varying(45)", maxLength: 45, nullable: true),
                SourceCode = table.Column<string>(type: "character varying(7)", maxLength: 7, nullable: true),
                SourceRetrievedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: true),
                ValuesEditedByUser = table.Column<bool>(type: "boolean", nullable: false),
                Name = table.Column<string>(type: "character varying(200)", maxLength: 200, nullable: false),
                Brand = table.Column<string>(type: "character varying(160)", maxLength: 160, nullable: true),
                Category = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false),
                KilocaloriesPer100Grams = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: false),
                ProteinGramsPer100Grams = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: true),
                CarbohydrateGramsPer100Grams = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: true),
                FatGramsPer100Grams = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: true),
                SaltGramsPer100Grams = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: true),
                FiberGramsPer100Grams = table.Column<decimal>(type: "numeric(10,2)", precision: 10, scale: 2, nullable: true),
                CaffeineMilligramsPer100Grams = table.Column<decimal>(type: "numeric(12,2)", precision: 12, scale: 2, nullable: true),
                Status = table.Column<string>(type: "character varying(16)", maxLength: 16, nullable: false),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_saved_foods", x => x.Id);
                table.UniqueConstraint("AK_saved_foods_UserId_Id", x => new { x.UserId, x.Id });
                table.CheckConstraint("CK_saved_foods_kcal", "\"KilocaloriesPer100Grams\" >= 0 AND \"KilocaloriesPer100Grams\" <= 950");
                table.CheckConstraint("CK_saved_foods_macros", "(\"ProteinGramsPer100Grams\" IS NULL OR \"ProteinGramsPer100Grams\" >= 0) AND (\"CarbohydrateGramsPer100Grams\" IS NULL OR \"CarbohydrateGramsPer100Grams\" >= 0) AND (\"FatGramsPer100Grams\" IS NULL OR \"FatGramsPer100Grams\" >= 0)");
                table.CheckConstraint("CK_saved_foods_name", "length(trim(\"Name\")) > 0");
                table.CheckConstraint("CK_saved_foods_origin", "\"Origin\" IN ('Own', 'Bls', 'OpenFoodFacts')");
                table.CheckConstraint("CK_saved_foods_status", "\"Status\" IN ('Active', 'Archived')");
                table.ForeignKey(
                    name: "FK_saved_foods_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "saved_food_barcodes",
            schema: "tracking",
            columns: table => new
            {
                UserId = table.Column<Guid>(type: "uuid", nullable: false),
                SavedFoodId = table.Column<Guid>(type: "uuid", nullable: false),
                Position = table.Column<int>(type: "integer", nullable: false),
                Barcode = table.Column<string>(type: "character varying(32)", maxLength: 32, nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_saved_food_barcodes", x => new { x.UserId, x.SavedFoodId, x.Position });
                table.CheckConstraint("CK_saved_food_barcodes_digits", "\"Barcode\" ~ '^[0-9]{4,32}$'");
                table.CheckConstraint("CK_saved_food_barcodes_position", "\"Position\" >= 0");
                table.ForeignKey(
                    name: "FK_saved_food_barcodes_saved_foods_UserId_SavedFoodId",
                    columns: x => new { x.UserId, x.SavedFoodId },
                    principalSchema: "tracking",
                    principalTable: "saved_foods",
                    principalColumns: new[] { "UserId", "Id" },
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_saved_food_barcodes_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateTable(
            name: "saved_food_portions",
            schema: "tracking",
            columns: table => new
            {
                UserId = table.Column<Guid>(type: "uuid", nullable: false),
                SavedFoodId = table.Column<Guid>(type: "uuid", nullable: false),
                Position = table.Column<int>(type: "integer", nullable: false),
                Label = table.Column<string>(type: "character varying(40)", maxLength: 40, nullable: false),
                Grams = table.Column<decimal>(type: "numeric(9,2)", precision: 9, scale: 2, nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_saved_food_portions", x => new { x.UserId, x.SavedFoodId, x.Position });
                table.CheckConstraint("CK_saved_food_portions_grams", "\"Grams\" > 0");
                table.CheckConstraint("CK_saved_food_portions_label", "length(trim(\"Label\")) > 0");
                table.CheckConstraint("CK_saved_food_portions_position", "\"Position\" >= 0");
                table.ForeignKey(
                    name: "FK_saved_food_portions_saved_foods_UserId_SavedFoodId",
                    columns: x => new { x.UserId, x.SavedFoodId },
                    principalSchema: "tracking",
                    principalTable: "saved_foods",
                    principalColumns: new[] { "UserId", "Id" },
                    onDelete: ReferentialAction.Cascade);
                table.ForeignKey(
                    name: "FK_saved_food_portions_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_saved_food_barcodes_UserId_Barcode",
            schema: "tracking",
            table: "saved_food_barcodes",
            columns: new[] { "UserId", "Barcode" });

        migrationBuilder.CreateIndex(
            name: "IX_saved_foods_UserId_Status",
            schema: "tracking",
            table: "saved_foods",
            columns: new[] { "UserId", "Status" });
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "saved_food_barcodes",
            schema: "tracking");

        migrationBuilder.DropTable(
            name: "saved_food_portions",
            schema: "tracking");

        migrationBuilder.DropTable(
            name: "saved_foods",
            schema: "tracking");
    }
}
