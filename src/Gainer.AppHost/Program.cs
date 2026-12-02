var builder = DistributedApplication.CreateBuilder(args);
var openFoodFactsContactEmail = builder.AddParameter("openfoodfacts-contact-email");

if (builder.ExecutionContext.IsPublishMode)
{
    builder.AddDockerComposeEnvironment("compose").WithDashboard(false);
    var productionPostgres = builder
        .AddPostgres("postgres")
        .WithDataVolume("gainer-postgres-data");
    var productionDatabase = productionPostgres.AddDatabase("gainer-db");
    var migrator = builder
        .AddDockerfile("migrator", "../..", "deploy/Dockerfile.migrator")
        .WithReference(productionDatabase)
        .WaitFor(productionDatabase);
    var productionApi = builder
        .AddDockerfile("api", "../..", "deploy/Dockerfile.api")
        .WithHttpEndpoint(targetPort: 8080, name: "http")
        .WithEnvironment("OpenFoodFacts__ContactEmail", openFoodFactsContactEmail)
        .WithEnvironment("MealEstimation__DailyRequestsPerUser", "20")
        .WithEnvironment("MealEstimation__MaximumConcurrentRequests", "2")
        .WithHttpHealthCheck("/health/ready")
        .WithReference(productionDatabase)
        .WaitForCompletion(migrator);
    builder
        .AddDockerfile("edge", "../..", "deploy/Dockerfile.edge")
        .WithHttpEndpoint(targetPort: 80, name: "http")
        .WaitFor(productionApi)
        .WithExternalHttpEndpoints();
    await builder.Build().RunAsync();
    return;
}

var postgres = builder
    .AddPostgres("postgres")
    .WithDataVolume("gainer-postgres-data");

var database = postgres.AddDatabase("gainer-db");

// Local S3 emulator for restore drills (deploy/RUNBOOK.md). MinIO no longer publishes container
// images, so this is SeaweedFS in its single-process mode, pinned to the multi-arch index digest.
// Its only access key comes from the environment; the generated secret is also the console password.
const string backupStorageAccessKey = "gainer-dev";
var backupStorageSecretKey = builder.AddParameter(
    "backup-storage-secret-key",
    new GenerateParameterDefault { MinLength = 32, Special = false },
    secret: true,
    persist: true);
var backupStorage = builder
    .AddContainer("backup-storage", "chrislusf/seaweedfs", "4.56")
    .WithImageSHA256("01e431db4f26c46be5c9a038e52931e7a067066b4d1fa3cbf08f720481f8466d")
    .WithArgs(
        "mini",
        "-dir=/data",
        "-bucket=gainer-backups",
        "-webdav=false",
        $"-admin.user={backupStorageAccessKey}")
    .WithArgs(context => context.Args.Add(ReferenceExpression.Create($"-admin.password={backupStorageSecretKey}")))
    .WithEnvironment("AWS_ACCESS_KEY_ID", backupStorageAccessKey)
    .WithEnvironment("AWS_SECRET_ACCESS_KEY", backupStorageSecretKey)
    .WithHttpEndpoint(targetPort: 8333, name: "s3")
    .WithHttpEndpoint(targetPort: 12535, name: "console")
    .WithVolume("gainer-seaweedfs-data", "/data")
    .WithLifetime(ContainerLifetime.Persistent);

builder
    .AddDotnetProject("api", "../Gainer.Api/Gainer.Api.csproj")
    .WithReference(database)
    .WithEnvironment("OpenFoodFacts__ContactEmail", openFoodFactsContactEmail)
    .WithEnvironment("MealEstimation__DailyRequestsPerUser", "20")
    .WithEnvironment("MealEstimation__MaximumConcurrentRequests", "2")
    .WaitFor(database)
    .WithExternalHttpEndpoints();

_ = backupStorage;

await builder.Build().RunAsync();
