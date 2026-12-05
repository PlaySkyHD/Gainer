using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Metadata;
using Npgsql;

namespace Gainer.IntegrationTests;

/// <summary>
/// The tables of the EF model that hold a reference to an account, found from the model itself: every non-owned entity
/// type with a property <c>UserId</c>, <c>AccountId</c> or <c>OwnerUserId</c> or a foreign key to <see cref="AppUser"/>,
/// plus <see cref="AppUser"/>. A new table with an account reference shows up here without anyone listing it.
/// </summary>
internal static class AccountDeletionTables
{
    private static readonly string[] OwnerPropertyNames = ["UserId", "AccountId", "OwnerUserId"];

    /// <summary>The only account table that may keep rows of a deleted account: the hash-only session markers.</summary>
    public static readonly Type AllowedRemainder = typeof(DeletedAccountSession);

    /// <summary>The full design-time model; no database connection is opened.</summary>
    public static IModel Model()
    {
        using AppDbContext context = PostgreSqlTestFixture.CreateContext("Host=localhost;Database=model-only");
        return context.GetService<IDesignTimeModel>().Model;
    }

    /// <summary>Every account table of the model with the column that names the account.</summary>
    public static IReadOnlyList<AccountTable> All(IModel model) =>
        model.GetEntityTypes()
            .Where(type => !type.IsOwned())
            .Select(type => (Type: type, Owner: OwnerProperty(type)))
            .Where(item => item.Owner is not null)
            .Select(item => new AccountTable(item.Type, item.Owner!))
            .OrderBy(table => table.Name, StringComparer.Ordinal)
            .ToArray();

    /// <summary>The account tables whose entity type no deletion step covers, except the allowed remainder.</summary>
    public static IReadOnlyList<Type> Missing(IModel model, IEnumerable<Type> coveredTypes)
    {
        var covered = coveredTypes.ToHashSet();
        return All(model)
            .Select(table => table.EntityType.ClrType)
            .Where(type => type != AllowedRemainder && !covered.Contains(type))
            .ToArray();
    }

    /// <summary>Rows per account table that reference the account.</summary>
    public static async Task<IReadOnlyDictionary<string, long>> CountRowsAsync(
        string connectionString,
        IEnumerable<AccountTable> tables,
        Guid accountId,
        CancellationToken cancellationToken)
    {
        var counts = new Dictionary<string, long>(StringComparer.Ordinal);
        await using var connection = new NpgsqlConnection(connectionString);
        await connection.OpenAsync(cancellationToken);
        foreach (AccountTable table in tables)
        {
            await using var command = new NpgsqlCommand(table.CountSql, connection);
            command.Parameters.AddWithValue("account", accountId);
            counts[table.Name] = (long)(await command.ExecuteScalarAsync(cancellationToken))!;
        }

        return counts;
    }

    private static IProperty? OwnerProperty(IEntityType type)
    {
        if (type.ClrType == typeof(AppUser))
        {
            return type.FindPrimaryKey()!.Properties.Single();
        }

        IProperty? named = OwnerPropertyNames.Select(type.FindProperty).FirstOrDefault(property => property is not null);
        if (named is not null)
        {
            return named;
        }

        IForeignKey[] toAccount = type.GetForeignKeys()
            .Where(key => key.PrincipalEntityType.ClrType == typeof(AppUser))
            .ToArray();
        if (toAccount.Length == 0)
        {
            return null;
        }

        Assert.HasCount(1, toAccount, $"{type.DisplayName()} references the account more than once.");
        return toAccount[0].Properties.Single();
    }
}

/// <summary>One account table and the column that names the account.</summary>
internal sealed class AccountTable(IEntityType entityType, IProperty owner)
{
    public IEntityType EntityType { get; } = entityType;

    public string Name { get; } = $"{entityType.GetSchema()}.{entityType.GetTableName()}";

    public string CountSql { get; } = BuildCountSql(entityType, owner);

    private static string BuildCountSql(IEntityType entityType, IProperty owner)
    {
        string table = entityType.GetTableName()!;
        string? schema = entityType.GetSchema();
        string column = owner.GetColumnName(StoreObjectIdentifier.Table(table, schema))!;
        return $"SELECT count(*) FROM \"{schema}\".\"{table}\" WHERE \"{column}\" = @account";
    }
}
