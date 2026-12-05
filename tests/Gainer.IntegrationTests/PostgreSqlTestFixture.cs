using DotNet.Testcontainers.Configurations;
using Gainer.Core.Access;
using Gainer.Core.Security;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Diagnostics;
using Npgsql;
using Testcontainers.PostgreSql;

namespace Gainer.IntegrationTests;

/// <summary>
/// One PostgreSQL server for the whole test run. Every test gets its own database, so tests stay isolated from each
/// other and run in parallel. Migrated databases are copies of a template that is migrated once per run.
/// </summary>
/// <remarks>
/// Testcontainers' resource reaper removes the server as soon as the test process ends, also after a crash or a
/// cancelled run. Stopping it in the run would add about 11 s for deleting all copies, so the run stops it itself
/// only when the reaper is turned off.
/// </remarks>
internal static class PostgreSqlTestFixture
{
    private const string TemplateDatabase = "gainer_template";

    // Every test leaves a connection pool for its own database behind. Short idle lifetimes close those connections
    // soon after the test, so parallel tests stay well below max_connections.
    private const int IdleSeconds = 1;

    private static readonly Lazy<Task<PostgreSqlContainer>> Server = new(StartServerAsync);

    /// <summary>A new database with the complete current schema.</summary>
    public static Task<string> CreateMigratedDatabaseAsync() => CreateDatabaseAsync(TemplateDatabase);

    /// <summary>A new empty database, for tests that apply migrations themselves.</summary>
    public static Task<string> CreateEmptyDatabaseAsync() => CreateDatabaseAsync(template: null);

    public static AppDbContext CreateContext(string connectionString, Guid? userId = null) =>
        CreateContext(connectionString, new FixtureUserContext(userId));

    public static AppDbContext CreateContext(string connectionString, IUserContext userContext) =>
        CreateContextWithInterceptors(connectionString, userContext);

    /// <summary>Stops the server when no resource reaper would remove it after the run.</summary>
    public static async Task StopIfNotReapedAsync()
    {
        if (Server.IsValueCreated && !TestcontainersSettings.ResourceReaperEnabled)
        {
            await (await Server.Value).DisposeAsync();
        }
    }

    /// <summary>A context with additional interceptors, e.g. to inject a database failure.</summary>
    public static AppDbContext CreateContextWithInterceptors(
        string connectionString,
        Guid userId,
        params IInterceptor[] interceptors) =>
        CreateContextWithInterceptors(connectionString, new FixtureUserContext(userId), interceptors);

    private static AppDbContext CreateContextWithInterceptors(
        string connectionString,
        IUserContext userContext,
        params IInterceptor[] interceptors)
    {
        var options = new DbContextOptionsBuilder<AppDbContext>()
            .UseNpgsql(connectionString, npgsql => npgsql.MigrationsHistoryTable(
                DatabaseSchemaVersion.MigrationHistoryTable,
                DatabaseSchemaVersion.MigrationHistorySchema))
            .AddInterceptors(
                [new UtcTimestampInterceptor(), new UserOwnershipInterceptor(userContext), .. interceptors])
            .Options;
        return new AppDbContext(options, userContext);
    }

    private static async Task<string> CreateDatabaseAsync(string? template)
    {
        PostgreSqlContainer server = await Server.Value;
        string databaseName = $"gainer_test_{Guid.NewGuid():N}";
        await ExecuteAsync(server, template is null
            ? $"CREATE DATABASE {Quote(databaseName)}"
            : $"CREATE DATABASE {Quote(databaseName)} TEMPLATE {Quote(template)}");
        return ConnectionString(server, databaseName, pooling: true);
    }

    private static async Task<PostgreSqlContainer> StartServerAsync()
    {
        PostgreSqlContainer server = new PostgreSqlBuilder("postgres:17.6-alpine")
            .WithDatabase("postgres")
            .WithUsername("postgres")
            .WithPassword("gainer-integration-tests")
            .WithCommand("-c", "max_connections=300")
            .Build();
        await server.StartAsync();

        // The template must have no open connection when a test copies it, so it is migrated without pooling.
        await ExecuteAsync(server, $"CREATE DATABASE {Quote(TemplateDatabase)}");
        await using AppDbContext context = CreateContext(ConnectionString(server, TemplateDatabase, pooling: false));
        await context.Database.MigrateAsync();
        await GrantHealthConsentToNewAccountsAsync(context);
        return server;
    }

    /// <summary>
    /// Every API test outside the consent tests needs an account that agreed to the health-data notice, and accounts
    /// are created in many places. A trigger in the template (never in a migration) gives each new account the current
    /// consent; tests of the consent itself remove it with <see cref="RemoveHealthConsentAsync" />.
    /// </summary>
    private static Task<int> GrantHealthConsentToNewAccountsAsync(AppDbContext context) =>
        context.Database.ExecuteSqlRawAsync(
            $$"""
            CREATE FUNCTION identity.test_grant_health_consent() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
                INSERT INTO identity.health_consents ("UserId", "Version", "GrantedAtUtc")
                VALUES (NEW."Id", {{HealthConsentPolicy.CurrentVersion}}, now())
                ON CONFLICT ("UserId") DO NOTHING;
                RETURN NEW;
            END $$;
            CREATE TRIGGER test_grant_health_consent AFTER INSERT ON identity.users
                FOR EACH ROW EXECUTE FUNCTION identity.test_grant_health_consent();
            """);

    /// <summary>Removes the consent the template trigger gave the account, as for an account before the update.</summary>
    public static async Task RemoveHealthConsentAsync(string connectionString, Guid userId)
    {
        await using var connection = new NpgsqlConnection(connectionString);
        await connection.OpenAsync();
        await using var command = new NpgsqlCommand(
            """DELETE FROM identity.health_consents WHERE "UserId" = @userId""",
            connection);
        command.Parameters.AddWithValue("userId", userId);
        await command.ExecuteNonQueryAsync();
    }

    private static async Task ExecuteAsync(PostgreSqlContainer server, string sql)
    {
        await using var connection = new NpgsqlConnection(ConnectionString(server, "postgres", pooling: false));
        await connection.OpenAsync();
        await using var command = new NpgsqlCommand(sql, connection);
        await command.ExecuteNonQueryAsync();
    }

    private static string ConnectionString(PostgreSqlContainer server, string database, bool pooling) =>
        new NpgsqlConnectionStringBuilder(server.GetConnectionString())
        {
            Database = database,
            Pooling = pooling,
            ConnectionIdleLifetime = IdleSeconds,
            ConnectionPruningInterval = IdleSeconds,
        }.ConnectionString;

    private static string Quote(string identifier) => new NpgsqlCommandBuilder().QuoteIdentifier(identifier);

    private sealed record FixtureUserContext(Guid? UserId) : IUserContext;
}
