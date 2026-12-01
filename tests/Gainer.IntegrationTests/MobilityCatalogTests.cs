using System.Security.Cryptography;
using System.Text;
using Gainer.Api.Controllers;
using Gainer.Contracts.Training;
using Gainer.Core.Training;
using Gainer.Infrastructure.Catalog;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class MobilityCatalogTests
{
    private const int DatasetEntries = 78;
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public void SnapshotIsCompleteUniqueAndSeparateFromTheStrengthCatalog()
    {
        MobilityCatalogDocument document = MobilityCatalogSnapshot.Document;
        IReadOnlyList<MobilityCatalogEntry> entries = document.Entries;

        Assert.AreEqual("2026.12.1-mobility", document.CatalogVersion);
        Assert.HasCount(DatasetEntries, entries);
        Assert.HasCount(entries.Count, entries.Select(item => item.Id).Distinct());
        Assert.HasCount(entries.Count, entries.Select(item => item.Name.ToUpperInvariant()).Distinct());
        Assert.HasCount(entries.Count, entries.Select(item => item.SourceId).Distinct());
        Assert.IsTrue(entries.All(item =>
            !string.IsNullOrWhiteSpace(item.Name) &&
            !string.IsNullOrWhiteSpace(item.EnglishName) &&
            !string.IsNullOrWhiteSpace(item.Instructions) &&
            !string.IsNullOrWhiteSpace(item.Equipment) &&
            item.Regions.Count > 0 &&
            item.Regions.All(region => MuscleRegions.Find(region) is not null)));
        Assert.IsTrue(entries.All(item => item.Instructions.Length <= 600));
        Assert.IsTrue(entries.All(item => item.DefaultDurationSeconds == (item.Kind == "foamRoll" ? 60 : 30)));
        Assert.IsTrue(entries.Select(item => item.Kind).Distinct().Order(StringComparer.Ordinal)
            .SequenceEqual(["foamRoll", "mobility", "stretch"]));
        // The six foam-roll entries of the dataset; cardio and conditioning stay out.
        Assert.HasCount(6, entries.Where(item => item.Kind == "foamRoll"));
        Assert.DoesNotContain(item => item.SourceId is "0685" or "2612" or "3224" or "0128", entries);

        HashSet<Guid> strength = ExerciseCatalogSnapshot.Document.Entries.Select(item => item.Id).ToHashSet();
        Assert.DoesNotContain(item => strength.Contains(item.Id), entries);
    }

    [TestMethod]
    [DataRow("1511", "0c4bab96-a5c1-58e1-bd9f-dc86e83e1a50")]
    [DataRow("0257", "93736fdd-5506-528b-b603-0b90f3b12df3")]
    [DataRow("2208", "eb4558ea-c220-53f2-988f-32fdb6be3da8")]
    public void IdsAreDeterministicUuidV5OfTheDatasetId(string datasetId, string expected)
    {
        MobilityCatalogEntry entry = MobilityCatalogSnapshot.Document.Entries.Single(item => item.SourceId == datasetId);

        Assert.AreEqual(DatasetId(datasetId), entry.Id);
        Assert.AreEqual(new Guid(expected), entry.Id);
    }

    [TestMethod]
    public async Task SeedSearchAndFiltersWorkAgainstPostgreSql()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid user = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var queries = new MobilityCatalogQueries(context);

        IReadOnlyList<MobilityCatalogItem> all = await queries.ListAsync(new MobilityCatalogFilter(), TestContext.CancellationToken);
        Assert.HasCount(DatasetEntries, all);
        Assert.AreSequenceEqual(
            all.Select(item => item.Name).Order(StringComparer.Ordinal).ToArray(),
            all.Select(item => item.Name).ToArray());

        // English name and optional plural s find the entry; the German name finds it too.
        foreach (string search in new[] { "hamstring", "stretch hamstrings", "Beinbeuger-Dehnung" })
        {
            IReadOnlyList<MobilityCatalogItem> found = await queries.ListAsync(new MobilityCatalogFilter(search), TestContext.CancellationToken);
            Assert.Contains(item => item.Id == DatasetId("1511"), found);
        }
        Assert.IsEmpty(await queries.ListAsync(new MobilityCatalogFilter("zzzz"), TestContext.CancellationToken));

        IReadOnlyList<MobilityCatalogItem> rollers = await queries.ListAsync(
            new MobilityCatalogFilter(Kind: MobilityExerciseKind.FoamRoll), TestContext.CancellationToken);
        Assert.HasCount(6, rollers);
        IReadOnlyList<MobilityCatalogItem> backRollers = await queries.ListAsync(
            new MobilityCatalogFilter(Kind: MobilityExerciseKind.FoamRoll, Region: "Back"), TestContext.CancellationToken);
        Assert.IsNotEmpty(backRollers);
        Assert.IsTrue(backRollers.All(item => item.Kind == MobilityExerciseKind.FoamRoll && item.Regions.Contains("back")));

        // The strength catalog does not contain the entries.
        Assert.IsFalse(await context.Exercises.AnyAsync(
            item => item.Name.Contains("Beinbeuger-Dehnung"), TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task EndpointListsEverythingWithoutPagingAndRequiresAuthorization()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, Guid.NewGuid());
        var controller = new MobilityCatalogController(new MobilityCatalogQueries(context));

        var result = (OkObjectResult)(await controller.List(TestContext.CancellationToken)).Result!;
        var response = (MobilityExerciseCatalogResponse)result.Value!;

        Assert.HasCount(DatasetEntries, response.Items);
        MobilityExerciseItemResponse item = response.Items.Single(entry => entry.Id == DatasetId("1511"));
        Assert.AreEqual("stretch", item.Kind);
        Assert.AreEqual("Hamstring Stretch", item.EnglishName);
        Assert.IsTrue(item.PerSide);
        Assert.AreEqual(30, item.DefaultDurationSeconds);
        Assert.IsNotNull(typeof(MobilityCatalogController).GetCustomAttributes(typeof(AuthorizeAttribute), true).SingleOrDefault());
    }

    private static Guid DatasetId(string datasetId)
    {
        byte[] namespaceBytes = new Guid("6ba7b811-9dad-11d1-80b4-00c04fd430c8").ToByteArray(bigEndian: true);
        byte[] name = Encoding.UTF8.GetBytes("https://github.com/hasaneyldrm/exercises-dataset#" + datasetId);
        byte[] hash = SHA1.HashData([.. namespaceBytes, .. name]);
        hash[6] = (byte)((hash[6] & 0x0F) | 0x50);
        hash[8] = (byte)((hash[8] & 0x3F) | 0x80);
        return new Guid(hash.AsSpan(0, 16), bigEndian: true);
    }
}
