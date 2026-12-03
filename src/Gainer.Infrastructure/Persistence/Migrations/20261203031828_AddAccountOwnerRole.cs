using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Gainer.Infrastructure.Persistence.Migrations;

/// <summary>
/// Separates the operator (AccountOwner) from admins (AccountOperator). Until now the only AccountOperator was the
/// operator who provisioned the server, so every existing AccountOperator also becomes AccountOwner. Without this the
/// operator account would lose the server command that checks AccountOwner. No schema change.
/// </summary>
public partial class AddAccountOwnerRole : Migration
{
    /// <inheritdoc />
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql(
            """
            INSERT INTO identity.roles ("Id", "Name", "NormalizedName", "ConcurrencyStamp")
            SELECT '5d3c3f0e-6a4e-4f7b-9a53-0b6a1f0c2d71', 'AccountOwner', 'ACCOUNTOWNER',
                   'a6f1c2de-0c2b-4c55-8f0e-3d0b9a7e4c12'
            WHERE NOT EXISTS (SELECT 1 FROM identity.roles WHERE "NormalizedName" = 'ACCOUNTOWNER');
            """);
        migrationBuilder.Sql(
            """
            INSERT INTO identity.user_roles ("UserId", "RoleId")
            SELECT operator_role_member."UserId", owner_role."Id"
            FROM identity.user_roles AS operator_role_member
            JOIN identity.roles AS operator_role
              ON operator_role."Id" = operator_role_member."RoleId"
             AND operator_role."NormalizedName" = 'ACCOUNTOPERATOR'
            CROSS JOIN identity.roles AS owner_role
            WHERE owner_role."NormalizedName" = 'ACCOUNTOWNER'
            ON CONFLICT DO NOTHING;
            """);
    }

    /// <inheritdoc />
    protected override void Down(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.Sql(
            """
            DELETE FROM identity.user_roles
            WHERE "RoleId" IN (SELECT "Id" FROM identity.roles WHERE "NormalizedName" = 'ACCOUNTOWNER');
            """);
        migrationBuilder.Sql(
            """
            DELETE FROM identity.roles WHERE "NormalizedName" = 'ACCOUNTOWNER';
            """);
    }
}
