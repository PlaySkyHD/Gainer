using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddCaffeineTracking : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_user_profiles_initialized_fields",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.AddColumn<TimeOnly>(
            name: "CaffeineBedtime",
            schema: "tracking",
            table: "user_profiles",
            type: "time without time zone",
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "CaffeineHalfLifeHours",
            schema: "tracking",
            table: "user_profiles",
            type: "numeric(3,1)",
            precision: 3,
            scale: 1,
            nullable: true);

        migrationBuilder.AddColumn<int>(
            name: "CaffeineToleranceMilligrams",
            schema: "tracking",
            table: "user_profiles",
            type: "integer",
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "CaffeineMilligrams",
            schema: "tracking",
            table: "reusable_meal_components",
            type: "numeric(12,2)",
            precision: 12,
            scale: 2,
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "CaffeineMilligramsPer100Grams",
            schema: "tracking",
            table: "reusable_meal_components",
            type: "numeric(12,2)",
            precision: 12,
            scale: 2,
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "CaffeineMilligrams",
            schema: "tracking",
            table: "nutrition_entries",
            type: "numeric(12,2)",
            precision: 12,
            scale: 2,
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "CaffeineMilligramsPerBasis",
            schema: "tracking",
            table: "nutrition_entries",
            type: "numeric(12,2)",
            precision: 12,
            scale: 2,
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "CaffeineMilligrams",
            schema: "tracking",
            table: "nutrition_day_template_entries",
            type: "numeric(12,2)",
            precision: 12,
            scale: 2,
            nullable: true);

        migrationBuilder.AddColumn<decimal>(
            name: "CaffeineMilligramsPerBasis",
            schema: "tracking",
            table: "nutrition_day_template_entries",
            type: "numeric(12,2)",
            precision: 12,
            scale: 2,
            nullable: true);

        migrationBuilder.AddCheckConstraint(
            name: "CK_user_profiles_caffeine_bedtime",
            schema: "tracking",
            table: "user_profiles",
            sql: "\"CaffeineBedtime\" IS NULL OR extract(second from \"CaffeineBedtime\") = 0");

        migrationBuilder.AddCheckConstraint(
            name: "CK_user_profiles_caffeine_half_life",
            schema: "tracking",
            table: "user_profiles",
            sql: "\"CaffeineHalfLifeHours\" IS NULL OR (\"CaffeineHalfLifeHours\" >= 1.5 AND \"CaffeineHalfLifeHours\" <= 10 AND mod(\"CaffeineHalfLifeHours\" * 2, 1) = 0)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_user_profiles_caffeine_tolerance",
            schema: "tracking",
            table: "user_profiles",
            sql: "\"CaffeineToleranceMilligrams\" IS NULL OR (\"CaffeineToleranceMilligrams\" >= 0 AND \"CaffeineToleranceMilligrams\" <= 200 AND \"CaffeineToleranceMilligrams\" % 5 = 0)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_user_profiles_initialized_fields",
            schema: "tracking",
            table: "user_profiles",
            sql: "\"InitializedFields\" >= 0 AND \"InitializedFields\" <= 511");

        migrationBuilder.AddCheckConstraint(
            name: "CK_reusable_meal_components_caffeine",
            schema: "tracking",
            table: "reusable_meal_components",
            sql: "(\"CaffeineMilligrams\" IS NULL OR \"CaffeineMilligrams\" >= 0) AND (\"CaffeineMilligramsPer100Grams\" IS NULL OR (\"CaffeineMilligramsPer100Grams\" >= 0 AND \"CaffeineMilligramsPer100Grams\" <= 100000))");

        migrationBuilder.AddCheckConstraint(
            name: "CK_nutrition_entries_caffeine",
            schema: "tracking",
            table: "nutrition_entries",
            sql: "(\"CaffeineMilligrams\" IS NULL OR \"CaffeineMilligrams\" >= 0) AND (\"CaffeineMilligramsPerBasis\" IS NULL OR \"CaffeineMilligramsPerBasis\" >= 0)");

        migrationBuilder.AddCheckConstraint(
            name: "CK_nutrition_day_template_entries_caffeine",
            schema: "tracking",
            table: "nutrition_day_template_entries",
            sql: "(\"CaffeineMilligrams\" IS NULL OR \"CaffeineMilligrams\" >= 0) AND (\"CaffeineMilligramsPerBasis\" IS NULL OR \"CaffeineMilligramsPerBasis\" >= 0)");
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropCheckConstraint(
            name: "CK_user_profiles_caffeine_bedtime",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.DropCheckConstraint(
            name: "CK_user_profiles_caffeine_half_life",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.DropCheckConstraint(
            name: "CK_user_profiles_caffeine_tolerance",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.DropCheckConstraint(
            name: "CK_user_profiles_initialized_fields",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.DropCheckConstraint(
            name: "CK_reusable_meal_components_caffeine",
            schema: "tracking",
            table: "reusable_meal_components");

        migrationBuilder.DropCheckConstraint(
            name: "CK_nutrition_entries_caffeine",
            schema: "tracking",
            table: "nutrition_entries");

        migrationBuilder.DropCheckConstraint(
            name: "CK_nutrition_day_template_entries_caffeine",
            schema: "tracking",
            table: "nutrition_day_template_entries");

        migrationBuilder.DropColumn(
            name: "CaffeineBedtime",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.DropColumn(
            name: "CaffeineHalfLifeHours",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.DropColumn(
            name: "CaffeineToleranceMilligrams",
            schema: "tracking",
            table: "user_profiles");

        migrationBuilder.DropColumn(
            name: "CaffeineMilligrams",
            schema: "tracking",
            table: "reusable_meal_components");

        migrationBuilder.DropColumn(
            name: "CaffeineMilligramsPer100Grams",
            schema: "tracking",
            table: "reusable_meal_components");

        migrationBuilder.DropColumn(
            name: "CaffeineMilligrams",
            schema: "tracking",
            table: "nutrition_entries");

        migrationBuilder.DropColumn(
            name: "CaffeineMilligramsPerBasis",
            schema: "tracking",
            table: "nutrition_entries");

        migrationBuilder.DropColumn(
            name: "CaffeineMilligrams",
            schema: "tracking",
            table: "nutrition_day_template_entries");

        migrationBuilder.DropColumn(
            name: "CaffeineMilligramsPerBasis",
            schema: "tracking",
            table: "nutrition_day_template_entries");

        migrationBuilder.AddCheckConstraint(
            name: "CK_user_profiles_initialized_fields",
            schema: "tracking",
            table: "user_profiles",
            sql: "\"InitializedFields\" >= 0 AND \"InitializedFields\" <= 63");
    }
}
