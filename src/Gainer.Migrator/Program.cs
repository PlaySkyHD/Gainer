using Gainer.Core.Security;
using Gainer.Infrastructure.Persistence;
using Gainer.Migrator;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

bool checkPending = PendingMigrationCheck.TryTakeSwitch(args, out string[] hostArgs);
HostApplicationBuilder builder = Host.CreateApplicationBuilder(hostArgs);
if (checkPending)
{
    // Standard output carries only the pending migration IDs; log messages go to standard error.
    builder.Logging.AddConsole(options => options.LogToStandardErrorThreshold = LogLevel.Trace);
}
builder.Services.AddSingleton<IUserContext, MigrationUserContext>();
builder.AddGainerPersistence();
using IHost host = builder.Build();
await using AsyncServiceScope scope = host.Services.CreateAsyncScope();
AppDbContext database = scope.ServiceProvider.GetRequiredService<AppDbContext>();
ILogger logger = scope.ServiceProvider.GetRequiredService<ILoggerFactory>().CreateLogger("Gainer.Migrator");

if (checkPending)
{
    return await PendingMigrationCheck.RunAsync(database, Console.Out, CancellationToken.None);
}

logger.LogInformation("Applying Gainer database migrations.");
await database.Database.MigrateAsync();
string[] pending = (await database.Database.GetPendingMigrationsAsync()).ToArray();
if (pending.Length > 0)
{
    throw new InvalidOperationException("Database migration did not reach the required schema version.");
}
if (logger.IsEnabled(LogLevel.Information))
{
    logger.LogInformation("Gainer database schema is current at {LatestMigration}.", DatabaseSchemaVersion.ExpectedMigrations[^1]);
}
return 0;

namespace Gainer.Migrator
{
    internal sealed class MigrationUserContext : IUserContext
    {
        public Guid? UserId => null;
    }
}
