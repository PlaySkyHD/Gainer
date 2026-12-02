using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Reports which migrations the database still lacks, without applying any. The deployment runs the migrator with
/// <see cref="Switch"/> first and backs the database up only when this check finds pending migrations.
/// </summary>
public static class PendingMigrationCheck
{
    public const string Switch = "--check-pending";

    /// <summary>Nothing is pending.</summary>
    public const int UpToDateExitCode = 0;

    /// <summary>At least one migration is pending. Any other non-zero exit code means the check itself failed.</summary>
    public const int PendingExitCode = 3;

    /// <summary>
    /// Removes <see cref="Switch"/> from the command line. The command-line configuration provider cannot read a
    /// switch without a value, so the migrator takes it out before building the host.
    /// </summary>
    public static bool TryTakeSwitch(string[] args, out string[] remaining)
    {
        remaining = args.Where(argument => argument != Switch).ToArray();
        return remaining.Length != args.Length;
    }

    /// <summary>
    /// Writes the ID of every pending migration to <paramref name="output"/>, one per line and nothing else, and
    /// returns the exit code. Without a migration history table every migration counts as pending; the check
    /// creates neither the table nor any other object.
    /// </summary>
    public static async Task<int> RunAsync(AppDbContext database, TextWriter output, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(database);
        ArgumentNullException.ThrowIfNull(output);

        string[] pending = (await database.Database.GetPendingMigrationsAsync(cancellationToken)).ToArray();
        foreach (string migration in pending)
        {
            await output.WriteAsync(migration + "\n");
        }
        await output.FlushAsync(cancellationToken);

        return pending.Length == 0 ? UpToDateExitCode : PendingExitCode;
    }
}
