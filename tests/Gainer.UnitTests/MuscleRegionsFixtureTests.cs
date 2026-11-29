using System.Text.Json;
using Gainer.Core.Training;
using static Gainer.UnitTests.ContractFixture;

namespace Gainer.UnitTests;

/// <summary>Body regions derive from primary muscles as in the app (contracts/fixtures/muscle-regions.json).</summary>
[TestClass]
public sealed class MuscleRegionsFixtureTests
{
    private const string FileName = "muscle-regions.json";

    public static IEnumerable<object[]> Cases => CaseNames(FileName);

    [TestMethod]
    [DynamicData(nameof(Cases))]
    public void RegionsMatchFixture(string caseName)
    {
        JsonElement testCase = Case(FileName, caseName);
        string[] primary = testCase.GetProperty("primaryMuscles").EnumerateArray().Select(item => item.GetString()!).ToArray();
        string[] expected = testCase.GetProperty("expected").EnumerateArray().Select(item => item.GetString()!).ToArray();

        CollectionAssert.AreEqual(expected, MuscleRegions.OfPrimary(primary).ToArray(), caseName);
    }

    [TestMethod]
    public void RegionTableMatchesFixture()
    {
        string path = Path.Combine(AppContext.BaseDirectory, "Fixtures", FileName);
        using JsonDocument document = JsonDocument.Parse(File.ReadAllText(path));
        JsonElement[] regions = document.RootElement.GetProperty("regions").EnumerateArray().ToArray();

        CollectionAssert.AreEqual(
            regions.Select(item => item.GetProperty("key").GetString()).ToArray(),
            MuscleRegions.All.Select(region => region.Key).ToArray());
        foreach (JsonElement item in regions)
        {
            MuscleRegion region = MuscleRegions.Find(item.GetProperty("key").GetString())!;
            Assert.AreEqual(item.GetProperty("label").GetString(), region.Label);
            CollectionAssert.AreEqual(
                item.GetProperty("muscles").EnumerateArray().Select(muscle => muscle.GetString()).ToArray(),
                region.Muscles.ToArray());
        }
    }

    [TestMethod]
    public void EveryKnownMuscleBelongsToExactlyOneRegion()
    {
        foreach (string muscle in MuscleKeys.Known)
        {
            Assert.AreEqual(1, MuscleRegions.All.Count(region => region.Muscles.Contains(muscle)), muscle);
        }
        Assert.AreEqual(MuscleKeys.Known.Count, MuscleRegions.All.Sum(region => region.Muscles.Count));
    }

    [TestMethod]
    public void UnknownRegionKeyIsNotFound()
    {
        Assert.IsNull(MuscleRegions.Find("neck"));
        Assert.IsNull(MuscleRegions.Find(null));
    }

    [TestMethod]
    public void RegionFilterParsesKeysIgnoringCase()
    {
        Assert.AreEqual(
            new ExerciseRegionFilter.InRegion(MuscleRegions.Find("arms")!),
            ExerciseRegionFilter.Parse("Arms"));
        Assert.AreEqual(
            new ExerciseRegionFilter.InRegion(MuscleRegions.Find("legs")!),
            ExerciseRegionFilter.Parse(" legs "));
        Assert.AreSame(ExerciseRegionFilter.WithoutPrimaryMuscles.Instance, ExerciseRegionFilter.Parse("None"));
        Assert.IsNull(ExerciseRegionFilter.Parse("neck"));
    }

    [TestMethod]
    public void MuscleKeysResolveToCanonicalKeysIgnoringCase()
    {
        Assert.AreEqual("triceps", MuscleKeys.Canonical("Triceps"));
        Assert.AreEqual("lowerBack", MuscleKeys.Canonical("LOWERBACK"));
        Assert.IsNull(MuscleKeys.Canonical("neck"));
        Assert.IsNull(MuscleKeys.Canonical(null));
    }
}
