using Gainer.Core.Training;

namespace Gainer.UnitTests;

[TestClass]
public sealed class ExerciseMuscleCorrectionPlannerTests
{
    private static readonly string[] Lats = ["lats"];
    private static readonly string[] BicepsAndForearms = ["biceps", "forearms"];
    private static readonly ExerciseMuscleCandidate LatPulldown = Candidate("Latzug", ["traps"], ["biceps"]);
    private static readonly ExerciseMuscleCandidate Row = Candidate("  Rudern  ", ["lats"], ["biceps", "rearDelts"]);

    [TestMethod]
    public void NameMatchesTrimmedAndCaseInsensitively()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [new ExerciseMuscleChange("  LATZUG ", ["lats"], ["biceps", "forearms"])],
            [LatPulldown, Row]);

        ExerciseMuscleCorrectionItem item = plan.Items.Single();
        Assert.AreEqual(ExerciseMuscleCorrectionStatus.Matched, item.Status);
        Assert.AreEqual("Latzug", item.Name);
        Assert.AreEqual(LatPulldown.ExerciseId, item.Exercise!.ExerciseId);
        Assert.AreSequenceEqual(Lats, item.Requested!.Primary.ToArray());
        Assert.AreSequenceEqual(BicepsAndForearms, item.Requested.Secondary.ToArray());
        Assert.IsTrue(plan.CanApply);
        Assert.HasCount(1, plan.Pending.ToList());
    }

    [TestMethod]
    public void StoredNameWithSpacesStillMatches()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [new ExerciseMuscleChange("rudern", ["lats"], ["biceps", "rearDelts"])],
            [LatPulldown, Row]);

        Assert.AreEqual(ExerciseMuscleCorrectionStatus.Unchanged, plan.Items.Single().Status);
        Assert.AreEqual("Rudern", plan.Items.Single().Name);
        Assert.IsTrue(plan.CanApply);
        Assert.IsEmpty(plan.Pending.ToList());
    }

    [TestMethod]
    public void ReorderedMusclesCountAsAChange()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [new ExerciseMuscleChange("Rudern", ["lats"], ["rearDelts", "biceps"])],
            [Row]);

        Assert.AreEqual(ExerciseMuscleCorrectionStatus.Matched, plan.Items.Single().Status);
    }

    [TestMethod]
    public void UnknownNameIsUnmatchedAndBlocksApplying()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [
                new ExerciseMuscleChange("Latzug", ["lats"], []),
                new ExerciseMuscleChange("Klimmzug", ["lats"], []),
            ],
            [LatPulldown]);

        Assert.AreEqual(ExerciseMuscleCorrectionStatus.Unmatched, plan.Items[1].Status);
        Assert.IsTrue(plan.HasUnmatched);
        Assert.IsFalse(plan.HasErrors);
        Assert.IsFalse(plan.CanApply);
    }

    [TestMethod]
    public void SharedNameIsAmbiguous()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [new ExerciseMuscleChange("Latzug", ["lats"], [])],
            [LatPulldown, Candidate("latzug", [], [])]);

        ExerciseMuscleCorrectionItem item = plan.Items.Single();
        Assert.AreEqual(ExerciseMuscleCorrectionStatus.Ambiguous, item.Status);
        Assert.IsNull(item.Exercise);
        Assert.IsTrue(plan.HasErrors);
    }

    [TestMethod]
    [DataRow("unknownMuscle", "biceps")]
    [DataRow("lats", "lats")]
    [DataRow("lats", "Biceps")]
    public void InvalidMuscleKeysAreRejected(string primary, string secondary)
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [new ExerciseMuscleChange("Latzug", [primary], [secondary])],
            [LatPulldown]);

        ExerciseMuscleCorrectionItem item = plan.Items.Single();
        Assert.AreEqual(ExerciseMuscleCorrectionStatus.Invalid, item.Status);
        Assert.IsNotNull(item.Error);
        Assert.IsTrue(plan.HasErrors);
    }

    [TestMethod]
    public void TooManyPrimaryMusclesAreRejected()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [new ExerciseMuscleChange("Latzug", ["lats", "traps", "biceps", "forearms"], [])],
            [LatPulldown]);

        Assert.AreEqual(ExerciseMuscleCorrectionStatus.Invalid, plan.Items.Single().Status);
    }

    [TestMethod]
    public void MissingListsAndNamesAreRejected()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [
                new ExerciseMuscleChange("Latzug", ["lats"], null),
                new ExerciseMuscleChange("   ", ["lats"], []),
            ],
            [LatPulldown]);

        Assert.IsTrue(plan.Items.All(item => item.Status == ExerciseMuscleCorrectionStatus.Invalid));
    }

    [TestMethod]
    public void RepeatedNamesAreRejected()
    {
        ExerciseMuscleCorrectionPlan plan = ExerciseMuscleCorrectionPlanner.Plan(
            [
                new ExerciseMuscleChange("Latzug", ["lats"], []),
                new ExerciseMuscleChange("latzug ", ["traps"], []),
            ],
            [LatPulldown]);

        Assert.IsTrue(plan.Items.All(item => item.Status == ExerciseMuscleCorrectionStatus.Invalid));
        Assert.IsFalse(plan.CanApply);
    }

    [TestMethod]
    public void EmptyOrOversizedRequestsAreRefused()
    {
        ExerciseMuscleChange[] tooMany = Enumerable.Range(0, ExerciseMuscleCorrectionPlanner.MaximumChanges + 1)
            .Select(index => new ExerciseMuscleChange($"Übung {index}", [], []))
            .ToArray();

        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => ExerciseMuscleCorrectionPlanner.Plan([], [LatPulldown]));
        Assert.ThrowsExactly<ArgumentOutOfRangeException>(() => ExerciseMuscleCorrectionPlanner.Plan(tooMany, [LatPulldown]));
    }

    private static ExerciseMuscleCandidate Candidate(string name, string[] primary, string[] secondary) =>
        new(Guid.NewGuid(), name, 1, new MuscleAssignment(primary, secondary));
}
