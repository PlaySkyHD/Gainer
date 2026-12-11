using System.Text.RegularExpressions;
using Gainer.Infrastructure.Catalog;
using Gainer.Infrastructure.Persistence.Migrations;
using Microsoft.EntityFrameworkCore.Migrations.Operations;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed partial class ExerciseCatalogSnapshotTests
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

        // The correction bumped the 103 base exercises of that time and the 11 base categories
        // that RemoveExerciseCategories later dropped.
        const int baseExercisesAtTheTime = 103;
        const int baseCategoriesAtTheTime = 11;
        Assert.HasCount(baseExercisesAtTheTime + baseCategoriesAtTheTime, updates);
    }

    [TestMethod]
    public void DatasetImportAddsGermanEntriesWithUniqueNamesAndStableIds()
    {
        IReadOnlyList<ExerciseCatalogEntry> entries = ExerciseCatalogSnapshot.Document.Entries;

        Assert.AreEqual("2026.12.1", ExerciseCatalogSnapshot.Document.CatalogVersion);
        Assert.IsGreaterThan(1_000, entries.Count);
        Assert.HasCount(entries.Count, entries.Select(item => item.Name.ToUpperInvariant()).Distinct());
        // Stretching, mobility and pure cardio are not part of the strength catalog.
        Assert.DoesNotContain(
            item => item.Name.Contains("dehnung", StringComparison.OrdinalIgnoreCase) &&
                !item.Name.StartsWith("Ausfallschritte", StringComparison.Ordinal),
            entries);
        Assert.DoesNotContain(item => item.Id == DatasetId("0685"), entries);
        // No near-duplicates: same equipment and the same words apart from punctuation, equipment and "Variante N".
        Assert.HasCount(entries.Count, entries.Select(item => (NameWords(item.Name), item.Equipment)).Distinct());
        Assert.IsTrue(entries.All(item => !string.IsNullOrWhiteSpace(item.Description) && !string.IsNullOrWhiteSpace(item.Equipment)));
        // Every catalog entry has an English name for search, e.g. "squats" finds the barbell squat.
        Assert.IsTrue(entries.All(item => !string.IsNullOrWhiteSpace(item.EnglishName)));
        Assert.AreEqual("Barbell Back Squat", entries.Single(item => item.Name == "Kniebeugen (Langhantel)").EnglishName);

        // Existing base exercises keep their ID and name.
        ExerciseCatalogEntry butterfly = entries.Single(item => item.Id == ButterflyMachineId);
        Assert.AreEqual("Butterfly (Maschine)", butterfly.Name);
        Assert.ContainsSingle(entries.Where(item => item.Name == "Bankdrücken (Langhantel)"));

        // Dataset IDs are UUIDv5 in the URL namespace. "0025" (barbell bench press) and "0334" (dumbbell lateral raise)
        // were merged into the existing entries.
        Assert.DoesNotContain(item => item.Id == DatasetId("0025"), entries);
        Assert.DoesNotContain(item => item.Id == DatasetId("0334"), entries);
        Assert.AreEqual(new Guid("1393f790-a84e-5884-9e40-8f0149a21848"), DatasetId("0396"));
        ExerciseCatalogEntry lateralRaise = entries.Single(item => item.Id == DatasetId("0396"));
        Assert.AreEqual("Seitheben sitzend (Kurzhantel)", lateralRaise.Name);
        Assert.AreEqual("sideDelts", lateralRaise.PrimaryMuscles[0]);
        Assert.AreEqual("Kurzhantel", lateralRaise.Equipment);
        Assert.AreEqual("Dumbbell Seated Lateral Raise", lateralRaise.EnglishName);
    }

    private static string NameWords(string name)
    {
        string folded = EquipmentAndVariant().Replace(name.ToLowerInvariant(), " ");
        return string.Join(' ', NonWord().Split(folded).Where(word => word.Length > 0).Order(StringComparer.Ordinal));
    }

    [GeneratedRegex("variante \\d+|kabelzug|kabel|kurzhantel|langhantel|maschine|sz-stange")]
    private static partial Regex EquipmentAndVariant();

    [GeneratedRegex("[^a-zäöüß0-9]+")]
    private static partial Regex NonWord();

    private static Guid DatasetId(string datasetId)
    {
        // RFC 4122 URL namespace.
        byte[] namespaceBytes = new Guid("6ba7b811-9dad-11d1-80b4-00c04fd430c8").ToByteArray(bigEndian: true);
        byte[] name = System.Text.Encoding.UTF8.GetBytes("https://github.com/hasaneyldrm/exercises-dataset#" + datasetId);
#pragma warning disable CA5350 // UUID v5 (RFC 4122) is defined over SHA-1; the hash only derives an id.
        byte[] hash = System.Security.Cryptography.SHA1.HashData([.. namespaceBytes, .. name]);
#pragma warning restore CA5350
        hash[6] = (byte)((hash[6] & 0x0F) | 0x50);
        hash[8] = (byte)((hash[8] & 0x3F) | 0x80);
        return new Guid(hash.AsSpan(0, 16), bigEndian: true);
    }
}
