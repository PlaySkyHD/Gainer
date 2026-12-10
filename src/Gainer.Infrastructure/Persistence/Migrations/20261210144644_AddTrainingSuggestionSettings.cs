using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddTrainingSuggestionSettings : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.AddColumn<bool>(
            name: "ShowSuggestionHint",
            schema: "training",
            table: "training_rest_settings",
            type: "boolean",
            nullable: false,
            defaultValue: true);

        migrationBuilder.AddColumn<bool>(
            name: "SuggestionsAsPreviousValues",
            schema: "training",
            table: "training_rest_settings",
            type: "boolean",
            nullable: false,
            defaultValue: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropColumn(
            name: "ShowSuggestionHint",
            schema: "training",
            table: "training_rest_settings");

        migrationBuilder.DropColumn(
            name: "SuggestionsAsPreviousValues",
            schema: "training",
            table: "training_rest_settings");
    }
}
