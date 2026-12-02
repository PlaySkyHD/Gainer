using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Logging.Console;
using Microsoft.Extensions.Options;
using Npgsql;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class PendingMigrationCheckTests
{
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task EmptyDatabaseReportsEveryMigrationAsPendingWithoutChangingTheSchema()
    {
        string connectionString = await PostgreSqlTestFixture.CreateEmptyDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        using var output = new StringWriter();

        int exitCode = await PendingMigrationCheck.RunAsync(context, output, TestContext.CancellationToken);

        Assert.AreEqual(PendingMigrationCheck.PendingExitCode, exitCode);
        Assert.AreSequenceEqual(
            DatabaseSchemaVersion.ExpectedMigrations.ToArray(),
            output.ToString().Split('\n', StringSplitOptions.RemoveEmptyEntries));
        Assert.AreEqual(0L, await CountUserTablesAsync(connectionString));
        Assert.AreEqual(0L, await CountGainerSchemasAsync(connectionString));
    }

    [TestMethod]
    public async Task MigratedDatabaseReportsNothingPending()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        string[] historyBefore = (await context.Database.GetAppliedMigrationsAsync(TestContext.CancellationToken)).ToArray();
        using var output = new StringWriter();

        int exitCode = await PendingMigrationCheck.RunAsync(context, output, TestContext.CancellationToken);

        Assert.AreEqual(PendingMigrationCheck.UpToDateExitCode, exitCode);
        Assert.AreEqual(string.Empty, output.ToString());
        Assert.AreSequenceEqual(
            historyBefore,
            (await context.Database.GetAppliedMigrationsAsync(TestContext.CancellationToken)).ToArray());
    }

    [TestMethod]
    public async Task PartlyMigratedDatabaseReportsOnlyTheMissingMigrations()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        string latest = DatabaseSchemaVersion.ExpectedMigrations[^1];
        await ExecuteAsync(
            connectionString,
            $"DELETE FROM \"{DatabaseSchemaVersion.MigrationHistorySchema}\".\"{DatabaseSchemaVersion.MigrationHistoryTable}\" WHERE \"MigrationId\" = @id",
            latest);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        using var output = new StringWriter();

        int exitCode = await PendingMigrationCheck.RunAsync(context, output, TestContext.CancellationToken);

        Assert.AreEqual(PendingMigrationCheck.PendingExitCode, exitCode);
        Assert.AreEqual(latest + "\n", output.ToString());
    }

    [TestMethod]
    public void CheckSwitchIsRemovedFromTheArgumentsAndOnlyRecognisedExactly()
    {
        string[] configuration = ["--Database:Host=db"];
        string[] withValue = ["--check-pending=true", .. configuration];

        Assert.IsTrue(PendingMigrationCheck.TryTakeSwitch(["--check-pending"], out string[] remaining));
        Assert.IsEmpty(remaining);
        Assert.IsTrue(PendingMigrationCheck.TryTakeSwitch([.. configuration, "--check-pending"], out remaining));
        Assert.AreSequenceEqual(configuration, remaining);
        Assert.IsFalse(PendingMigrationCheck.TryTakeSwitch(withValue, out remaining));
        Assert.AreSequenceEqual(withValue, remaining);
        Assert.IsFalse(PendingMigrationCheck.TryTakeSwitch([], out remaining));
        Assert.IsEmpty(remaining);
    }

    [TestMethod]
    public void CheckModeHostReadsTheRemainingArgumentsAndLogsToStandardError()
    {
        HostApplicationBuilder builder = PendingMigrationCheck.CreateHostBuilder(
            ["--Database:Host=db.example.test", "--check-pending"], out bool checkPending);
        using IHost host = builder.Build();

        Assert.IsTrue(checkPending);
        Assert.AreEqual("db.example.test", builder.Configuration["Database:Host"]);
        Assert.AreEqual(LogLevel.Trace, ConsoleThreshold(host));
    }

    [TestMethod]
    public void MigrationHostKeepsTheDefaultConsoleLogging()
    {
        HostApplicationBuilder builder = PendingMigrationCheck.CreateHostBuilder(
            ["--Database:Host=db.example.test"], out bool checkPending);
        using IHost host = builder.Build();

        Assert.IsFalse(checkPending);
        Assert.AreEqual("db.example.test", builder.Configuration["Database:Host"]);
        Assert.AreEqual(LogLevel.None, ConsoleThreshold(host));
    }

    private static LogLevel ConsoleThreshold(IHost host) =>
        host.Services.GetRequiredService<IOptionsMonitor<ConsoleLoggerOptions>>().CurrentValue.LogToStandardErrorThreshold;

    private async Task<long> CountUserTablesAsync(string connectionString) =>
        await ScalarAsync(
            connectionString,
            "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema NOT IN ('pg_catalog', 'information_schema')");

    private async Task<long> CountGainerSchemasAsync(string connectionString) =>
        await ScalarAsync(
            connectionString,
            $"SELECT COUNT(*) FROM information_schema.schemata WHERE schema_name IN ({string.Join(", ", DatabaseSchemas.All.Select(schema => $"'{schema}'"))})");

    private async Task<long> ScalarAsync(string connectionString, string sql)
    {
        await using var connection = new NpgsqlConnection(connectionString);
        await connection.OpenAsync(TestContext.CancellationToken);
        await using var command = new NpgsqlCommand(sql, connection);
        return (long)(await command.ExecuteScalarAsync(TestContext.CancellationToken))!;
    }

    private async Task ExecuteAsync(string connectionString, string sql, string id)
    {
        await using var connection = new NpgsqlConnection(connectionString);
        await connection.OpenAsync(TestContext.CancellationToken);
        await using var command = new NpgsqlCommand(sql, connection);
        command.Parameters.AddWithValue("id", id);
        await command.ExecuteNonQueryAsync(TestContext.CancellationToken);
    }
}
