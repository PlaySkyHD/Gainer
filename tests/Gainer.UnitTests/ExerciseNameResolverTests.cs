using Gainer.Core.Insights;
using Gainer.Core.Training;

namespace Gainer.UnitTests;

/// <summary>Exercises are found by ID or name in the user's catalog loaded with the context.</summary>
[TestClass]
public sealed class ExerciseNameResolverTests
{
    [TestMethod]
    public void ExactNameWinsOverMoreThanTenPartialMatches()
    {
        CatalogExerciseInput exact = Exercise("Latzug");
        CatalogExerciseInput[] partial = Enumerable.Range(1, 12).Select(index => Exercise($"Latzug Variante {index}")).ToArray();
        ExerciseCatalogIndex catalog = ExerciseCatalogIndex.Of([.. partial, exact]);

        ExerciseLookup lookup = ExerciseNameResolver.Resolve(catalog, new ExerciseSelector(null, "  latzug "));

        Assert.AreEqual(exact, lookup.Exercise);
        Assert.IsFalse(lookup.IsAmbiguous);
    }

    [TestMethod]
    public void ActiveExactNameWinsOverArchivedDuplicate()
    {
        CatalogExerciseInput archived = Exercise("Latzug", custom: true, archived: true);
        CatalogExerciseInput active = Exercise("Latzug", custom: true);

        ExerciseLookup lookup = ExerciseNameResolver.Resolve(
            ExerciseCatalogIndex.Of([archived, active]), new ExerciseSelector(null, "Latzug"));

        Assert.AreEqual(active, lookup.Exercise);
    }

    [TestMethod]
    public void ArchivedExactNameCountsOnlyWhenUnique()
    {
        CatalogExerciseInput first = Exercise("Alter Latzug", custom: true, archived: true);
        CatalogExerciseInput second = Exercise("Alter Latzug", custom: true, archived: true);

        Assert.AreEqual(first, ExerciseNameResolver.Resolve(
            ExerciseCatalogIndex.Of([first]), new ExerciseSelector(null, "alter latzug")).Exercise);
        ExerciseLookup ambiguous = ExerciseNameResolver.Resolve(
            ExerciseCatalogIndex.Of([first, second]), new ExerciseSelector(null, "Alter Latzug"));
        Assert.IsTrue(ambiguous.IsAmbiguous);
        Assert.HasCount(2, ambiguous.Candidates);
        Assert.StartsWith("Alter Latzug (eigene, archiviert, ID ", ExerciseNameResolver.Describe(first));
    }

    [TestMethod]
    public void PartialNamesSearchOnlyActiveExercises()
    {
        CatalogExerciseInput active = Exercise("Latzug eng");
        CatalogExerciseInput archived = Exercise("Latzug breit", archived: true);
        CatalogExerciseInput other = Exercise("Latzug neutral");

        Assert.AreEqual(active, ExerciseNameResolver.Resolve(
            ExerciseCatalogIndex.Of([active, archived]), new ExerciseSelector(null, "zug")).Exercise);
        ExerciseLookup ambiguous = ExerciseNameResolver.Resolve(
            ExerciseCatalogIndex.Of([other, active, archived]), new ExerciseSelector(null, "Latzug"));
        Assert.AreSequenceEqual(new[] { active, other }, ambiguous.Candidates.ToArray());
        Assert.StartsWith("Latzug eng (Katalog, ID ", ExerciseNameResolver.Describe(active));
    }

    [TestMethod]
    public void OwnExerciseWinsOverABaseExerciseWithTheSameName()
    {
        CatalogExerciseInput catalogEntry = Exercise("Seitheben sitzend (Kurzhantel)");
        CatalogExerciseInput own = Exercise("Seitheben sitzend (Kurzhantel)", custom: true);

        ExerciseLookup lookup = ExerciseNameResolver.Resolve(
            ExerciseCatalogIndex.Of([catalogEntry, own]), new ExerciseSelector(null, "seitheben sitzend (kurzhantel)"));

        Assert.AreEqual(own, lookup.Exercise);
    }

    [TestMethod]
    public void AmbiguousCandidatesListOwnExercisesFirst()
    {
        CatalogExerciseInput[] catalogEntries = Enumerable.Range(1, 12).Select(index => Exercise($"A Latzug {index}")).ToArray();
        CatalogExerciseInput own = Exercise("Z Latzug", custom: true);

        ExerciseLookup lookup = ExerciseNameResolver.Resolve(
            ExerciseCatalogIndex.Of([.. catalogEntries, own]), new ExerciseSelector(null, "Latzug"));

        Assert.IsTrue(lookup.IsAmbiguous);
        Assert.AreEqual(own, lookup.Candidates[0]);
    }

    [TestMethod]
    public void UnknownIdsAndNamesAndBlankNamesFindNothing()
    {
        ExerciseCatalogIndex catalog = ExerciseCatalogIndex.Of([Exercise("Latzug")]);

        Assert.AreEqual(ExerciseLookup.NotFound, ExerciseNameResolver.Resolve(catalog, new ExerciseSelector(Guid.NewGuid(), null)));
        Assert.IsNull(ExerciseNameResolver.Resolve(catalog, new ExerciseSelector(null, "Kniebeuge")).Exercise);
        Assert.IsFalse(ExerciseNameResolver.Resolve(catalog, new ExerciseSelector(null, "  ")).IsAmbiguous);
    }

    [TestMethod]
    public void TheIndexKeepsTheFirstEntryOfAnId()
    {
        CatalogExerciseInput first = Exercise("Latzug");
        CatalogExerciseInput duplicate = first with { Name = "Kopie" };

        ExerciseCatalogIndex catalog = ExerciseCatalogIndex.Of([first, duplicate]);

        Assert.HasCount(1, catalog.Items);
        Assert.AreEqual("Latzug", catalog.Find(first.ExerciseId)!.Name);
        Assert.AreEqual("lats", catalog.MusclesOf(Exercise("Fremd")).Primary.Single());
    }

    private static CatalogExerciseInput Exercise(string name, bool custom = false, bool archived = false) =>
        new(Guid.NewGuid(), name, ExerciseType.Strength, null, custom, archived, ["lats"], []);
}
