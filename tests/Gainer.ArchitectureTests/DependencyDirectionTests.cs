using System.Runtime.InteropServices;
using System.Text.Json;

namespace Gainer.ArchitectureTests;

[TestClass]
public sealed class DependencyDirectionTests
{
    private const string BuildOnlyAnalyzer = "SonarAnalyzer.CSharp";
    private static readonly string[] FrameworksCoreMustNotUse = ["Microsoft.EntityFrameworkCore", "Microsoft.AspNetCore", "Npgsql"];

    [TestMethod]
    public void CoreDoesNotReferenceInfrastructure()
    {
        var referencedAssemblyNames = typeof(Gainer.Core.Security.IUserContext)
            .Assembly
            .GetReferencedAssemblies()
            .Select(reference => reference.Name);

        Assert.DoesNotContain("Gainer.Infrastructure", referencedAssemblyNames.ToArray());
    }

    [TestMethod]
    public void CoreDependsNeitherOnEntityFrameworkNorAspNetCoreNorNpgsql()
    {
        string[] used = SourceAssemblies.Core.GetReferencedAssemblies()
            .Select(reference => reference.Name!)
            .Concat(LockedPackages("Gainer.Core"))
            .Where(name => FrameworksCoreMustNotUse.Any(framework =>
                name == framework || name.StartsWith(framework + ".", StringComparison.Ordinal)))
            .ToArray();

        Assert.IsEmpty(used, "Core must not depend on: " + string.Join(", ", used));
    }

    [TestMethod]
    public void ContractsUseNoPackageAndOnlyTheBaseRuntime()
    {
        string runtimeDirectory = RuntimeEnvironment.GetRuntimeDirectory();
        string[] outsideRuntime = SourceAssemblies.Contracts.GetReferencedAssemblies()
            .Select(reference => reference.Name!)
            .Where(name => !File.Exists(Path.Combine(runtimeDirectory, name + ".dll")))
            .ToArray();

        Assert.IsEmpty(LockedPackages("Gainer.Contracts"), "Contracts must not reference packages.");
        Assert.IsEmpty(outsideRuntime, "Contracts must use only the base runtime: " + string.Join(", ", outsideRuntime));
    }

    [TestMethod]
    public void ContractsDoNotReferenceImplementationProjects()
    {
        string?[] referencedAssemblyNames = typeof(Gainer.Contracts.System.SystemStatusResponse)
            .Assembly
            .GetReferencedAssemblies()
            .Select(reference => reference.Name)
            .ToArray();

        Assert.DoesNotContain("Gainer.Api", referencedAssemblyNames);
        Assert.DoesNotContain("Gainer.Core", referencedAssemblyNames);
        Assert.DoesNotContain("Gainer.Infrastructure", referencedAssemblyNames);
    }

    [TestMethod]
    public void InfrastructureDoesNotReferenceApiOrContracts()
    {
        string?[] referencedAssemblyNames = typeof(Gainer.Infrastructure.Persistence.AppDbContext)
            .Assembly
            .GetReferencedAssemblies()
            .Select(reference => reference.Name)
            .ToArray();

        Assert.DoesNotContain("Gainer.Api", referencedAssemblyNames);
        Assert.DoesNotContain("Gainer.Contracts", referencedAssemblyNames);
    }

    [TestMethod]
    public void ControllersDoNotReceiveTheDatabaseContextDirectly()
    {
        Type databaseContextType = typeof(Gainer.Infrastructure.Persistence.AppDbContext);
        Type[] controllerTypes = typeof(Program).Assembly.GetTypes()
            .Where(type => typeof(Microsoft.AspNetCore.Mvc.ControllerBase).IsAssignableFrom(type))
            .ToArray();

        bool hasDirectContextDependency = controllerTypes
            .SelectMany(type => type.GetConstructors())
            .SelectMany(constructor => constructor.GetParameters())
            .Any(parameter => parameter.ParameterType == databaseContextType);

        Assert.IsFalse(hasDirectContextDependency);
    }

    [TestMethod]
    public void AccountOperatorProvisioningDependsOnlyOnIdentityAndConfiguration()
    {
        Type[] dependencies = typeof(Gainer.Api.Security.InitialAccountOperatorProvisioner)
            .GetConstructors()
            .SelectMany(constructor => constructor.GetParameters())
            .Select(parameter => parameter.ParameterType)
            .ToArray();

        Assert.DoesNotContain(type =>
            typeof(Gainer.Core.Security.IUserScopedRepository).IsAssignableFrom(type), dependencies);
        Assert.DoesNotContain(type =>
            type.Namespace?.Contains("Insights", StringComparison.Ordinal) == true, dependencies);
        Assert.IsFalse(dependencies.Contains(typeof(Gainer.Infrastructure.Persistence.AppDbContext)));
    }

    [TestMethod]
    public void AccountStatusManagementDoesNotDependOnFitnessRepositoriesOrInsights()
    {
        Type[] dependencies = new[]
            {
                typeof(Gainer.Infrastructure.Persistence.AccountStatusService),
                typeof(Gainer.Infrastructure.Persistence.AccountDirectoryService),
            }
            .SelectMany(type => type.GetConstructors())
            .SelectMany(constructor => constructor.GetParameters())
            .Select(parameter => parameter.ParameterType)
            .ToArray();

        Assert.DoesNotContain(type =>
            typeof(Gainer.Core.Security.IUserScopedRepository).IsAssignableFrom(type), dependencies);
        Assert.DoesNotContain(type =>
            type.Namespace?.Contains("Insights", StringComparison.Ordinal) == true, dependencies);
        Assert.IsFalse(dependencies.Contains(typeof(Gainer.Infrastructure.Persistence.AppDbContext)));
    }

    // Every package the project restores, direct or transitive, from its committed lock file.
    /// <summary>
    /// Packages in the project's lock file. The Sonar analyzer (Directory.Build.props) only runs in the build and does
    /// not reach the compiled assembly, so it does not count as a dependency.
    /// </summary>
    private static string[] LockedPackages(string project)
    {
        string lockFile = Path.Combine(RepositoryRoot.Path, "src", project, "packages.lock.json");
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(lockFile));
        return document.RootElement.GetProperty("dependencies")
            .EnumerateObject()
            .SelectMany(framework => framework.Value.EnumerateObject())
            .Select(package => package.Name)
            .Where(name => name != BuildOnlyAnalyzer)
            .ToArray();
    }
}
