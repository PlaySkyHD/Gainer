using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <inheritdoc />
public partial class AddUserProfile : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "user_profiles",
            schema: "tracking",
            columns: table => new
            {
                Id = table.Column<Guid>(type: "uuid", nullable: false),
                BirthDate = table.Column<DateOnly>(type: "date", nullable: true),
                HeightCm = table.Column<decimal>(type: "numeric(4,1)", precision: 4, scale: 1, nullable: true),
                Sex = table.Column<string>(type: "character varying(8)", maxLength: 8, nullable: true),
                MaxHeartRateBpm = table.Column<int>(type: "integer", nullable: true),
                RestingHeartRateBpm = table.Column<int>(type: "integer", nullable: true),
                WeightUnit = table.Column<string>(type: "character varying(8)", maxLength: 8, nullable: true),
                InitializedFields = table.Column<int>(type: "integer", nullable: false),
                CreatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                UpdatedAtUtc = table.Column<DateTime>(type: "timestamp with time zone", nullable: false),
                Version = table.Column<long>(type: "bigint", nullable: false),
                UserId = table.Column<Guid>(type: "uuid", nullable: false)
            },
            constraints: table =>
            {
                table.PrimaryKey("PK_user_profiles", x => x.Id);
                table.CheckConstraint("CK_user_profiles_birth_date", "\"BirthDate\" IS NULL OR \"BirthDate\" >= DATE '1900-01-01'");
                table.CheckConstraint("CK_user_profiles_height", "\"HeightCm\" IS NULL OR (\"HeightCm\" >= 100 AND \"HeightCm\" <= 250)");
                table.CheckConstraint("CK_user_profiles_initialized_fields", "\"InitializedFields\" >= 0 AND \"InitializedFields\" <= 63");
                table.CheckConstraint("CK_user_profiles_max_heart_rate", "\"MaxHeartRateBpm\" IS NULL OR (\"MaxHeartRateBpm\" >= 100 AND \"MaxHeartRateBpm\" <= 250)");
                table.CheckConstraint("CK_user_profiles_resting_heart_rate", "\"RestingHeartRateBpm\" IS NULL OR (\"RestingHeartRateBpm\" >= 30 AND \"RestingHeartRateBpm\" <= 120)");
                table.CheckConstraint("CK_user_profiles_sex", "\"Sex\" IS NULL OR \"Sex\" IN ('Male', 'Female')");
                table.CheckConstraint("CK_user_profiles_weight_unit", "\"WeightUnit\" IS NULL OR \"WeightUnit\" IN ('Kg', 'Lb')");
                table.ForeignKey(
                    name: "FK_user_profiles_users_UserId",
                    column: x => x.UserId,
                    principalSchema: "identity",
                    principalTable: "users",
                    principalColumn: "Id",
                    onDelete: ReferentialAction.Cascade);
            });

        migrationBuilder.CreateIndex(
            name: "IX_user_profiles_UserId",
            schema: "tracking",
            table: "user_profiles",
            column: "UserId",
            unique: true);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.DropTable(
            name: "user_profiles",
            schema: "tracking");
    }
}
