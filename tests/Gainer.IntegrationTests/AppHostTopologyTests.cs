using System.Reflection;
using Aspire.Hosting.ApplicationModel;
using Aspire.Hosting.Dotnet;
using Aspire.Hosting.Testing;
using Microsoft.Extensions.Configuration.UserSecrets;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class AppHostTopologyTests
{
    private static readonly string[] ExpectedResourceNames = ["postgres", "gainer-db", "backup-storage", "api"];
    private static readonly string[] ExpectedBackupStorageEndpoints = ["s3", "console"];

    [TestMethod]
    public async Task AppHostDefinesPostgresS3EmulatorAndApiWithReferences()
    {
        var appHost = await DistributedApplicationTestingBuilder
            .CreateAsync<Projects.Gainer_AppHost>(TestContext.CancellationToken);

        var resources = appHost.Resources.ToDictionary(resource => resource.Name);

        CollectionAssert.IsSubsetOf(
            ExpectedResourceNames,
            resources.Keys.ToArray());

        Assert.IsInstanceOfType<PostgresServerResource>(resources["postgres"]);
        Assert.IsInstanceOfType<PostgresDatabaseResource>(resources["gainer-db"]);
        var backupStorage = Assert.IsInstanceOfType<ContainerResource>(resources["backup-storage"]);
        Assert.IsTrue(backupStorage.TryGetContainerImageName(out var backupStorageImage));
        Assert.AreEqual(
            "chrislusf/seaweedfs@sha256:01e431db4f26c46be5c9a038e52931e7a067066b4d1fa3cbf08f720481f8466d",
            backupStorageImage);
        CollectionAssert.IsSubsetOf(
            ExpectedBackupStorageEndpoints,
            backupStorage.Annotations.OfType<EndpointAnnotation>().Select(endpoint => endpoint.Name).ToArray());
        Assert.IsInstanceOfType<DotnetProjectResource>(resources["api"]);
        AssertHasReference(resources["api"], resources["gainer-db"]);
    }

    [TestMethod]
    public async Task AppHostReadsLocalParametersFromUserSecrets()
    {
        var appHost = await DistributedApplicationTestingBuilder
            .CreateAsync<Projects.Gainer_AppHost>(TestContext.CancellationToken);

        Assert.IsNotNull(appHost.AppHostAssembly?.GetCustomAttribute<UserSecretsIdAttribute>());
    }

    private static void AssertHasReference(IResource source, IResource target)
    {
        var referencedResources = source.Annotations
            .OfType<ResourceRelationshipAnnotation>()
            .Where(annotation => annotation.Type == "Reference")
            .Select(annotation => annotation.Resource);

        Assert.Contains(target, referencedResources.ToArray());
    }

    public TestContext TestContext { get; set; } = null!;
}
