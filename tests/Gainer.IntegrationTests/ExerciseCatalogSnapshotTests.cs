using Gainer.Infrastructure.Catalog;
using Gainer.Infrastructure.Persistence.Migrations;
using Microsoft.EntityFrameworkCore.Migrations.Operations;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class ExerciseCatalogSnapshotTests
{
    private static readonly Guid ButterflyMachineId = new("9f814341-7b1e-5432-8829-f614d124e1c9");
    private static readonly string[] ChestOnly = ["chest"];

    [TestMethod]
    public void ButterflyMachineTrainsOnlyTheChest()
    {
        ExerciseCatalogEntry entry = ExerciseCatalogSnapshot.Document.Entries.Single(item => item.Id == ButterflyMachineId);

        Assert.AreEqual("Butterfly (Maschine)", entry.Name);
        Assert.AreSequenceEqual(ChestOnly, entry.PrimaryMuscles.ToArray());
        Assert.IsEmpty(entry.SecondaryMuscles);
        Assert.AreEqual("2026.11.1", ExerciseCatalogSnapshot.Document.CatalogVersion);
    }

    [TestMethod]
    public void CorrectionMigrationUpdatesTheSeededButterflyRowAndCatalogVersion()
    {
        List<UpdateDataOperation> updates = new CorrectButterflyMuscles().UpOperations
            .OfType<UpdateDataOperation>()
            .ToList();

        UpdateDataOperation butterfly = updates.Single(item =>
            item.Table == "exercises" && Equals(item.KeyValues[0, 0], ButterflyMachineId));
        int secondaryColumn = Array.IndexOf(butterfly.Columns, "SecondaryMuscles");
        int versionColumn = Array.IndexOf(butterfly.Columns, "CatalogVersion");
        Assert.IsGreaterThanOrEqualTo(0, secondaryColumn);
        Assert.IsEmpty((string[])butterfly.Values[0, secondaryColumn]!);
        Assert.AreEqual("2026.11.1", butterfly.Values[0, versionColumn]);

        // The correction also bumped the 11 base categories that RemoveExerciseCategories later dropped.
        const int baseCategoriesAtTheTime = 11;
        int seededRows = ExerciseCatalogSnapshot.Document.Entries.Count + baseCategoriesAtTheTime;
        Assert.HasCount(seededRows, updates);
    }
}
