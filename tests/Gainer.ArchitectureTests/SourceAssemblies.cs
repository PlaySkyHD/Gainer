using System.CodeDom.Compiler;
using System.Reflection;
using System.Runtime.CompilerServices;

namespace Gainer.ArchitectureTests;

/// <summary>The backend assemblies under <c>src</c> and the types written by hand in them.</summary>
internal static class SourceAssemblies
{
    // EF Core migrations are generated and excluded from Sonar (ci.yml, job backend) and from the analyzers.
    private const string MigrationsNamespace = "Gainer.Infrastructure.Persistence.Migrations";

    public static Assembly Api { get; } = typeof(Program).Assembly;

    public static Assembly Core { get; } = typeof(Gainer.Core.Security.IUserContext).Assembly;

    public static Assembly Infrastructure { get; } = typeof(Gainer.Infrastructure.Persistence.AppDbContext).Assembly;

    public static Assembly Contracts { get; } = typeof(Gainer.Contracts.System.SystemStatusResponse).Assembly;

    public static Assembly ServiceDefaults { get; } = typeof(Gainer.ServiceDefaults.GainerHealthCheckTags).Assembly;

    public static IReadOnlyList<Assembly> All { get; } = [Api, Core, Infrastructure, Contracts, ServiceDefaults];

    /// <summary>Classes, records, structs and interfaces from source files, without generated code.</summary>
    public static IReadOnlyList<Type> WrittenTypes { get; } = All
        .SelectMany(assembly => assembly.GetTypes())
        .Where(IsWritten)
        .ToArray();

    public static bool IsGenerated(MemberInfo member) =>
        member.Name.Contains('<', StringComparison.Ordinal)
        || member.IsDefined(typeof(CompilerGeneratedAttribute), inherit: false)
        || member.IsDefined(typeof(GeneratedCodeAttribute), inherit: false);

    public static string Describe(Type type) => (type.FullName ?? type.Name).Replace('+', '.');

    private static bool IsWritten(Type type)
    {
        if (type.Namespace?.StartsWith(MigrationsNamespace, StringComparison.Ordinal) == true)
        {
            return false;
        }

        for (Type? current = type; current is not null; current = current.DeclaringType)
        {
            if (IsGenerated(current))
            {
                return false;
            }
        }

        return true;
    }
}
