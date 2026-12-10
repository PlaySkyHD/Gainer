using System.ComponentModel.DataAnnotations;
using System.Reflection;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Sync;

namespace Gainer.UnitTests;

[TestClass]
public sealed class SyncContractTests
{
    private static readonly int[] ExpectedProtocolWindow = [2, 19];

    [TestMethod]
    public void ClientRequestsCannotSelectAUserIdentity()
    {
        Type[] requestTypes =
        [
            typeof(PushMutationRequest),
            typeof(ResourceVersionRequest),
            typeof(RegisterSyncClientRequest),
        ];
        Assert.DoesNotContain(property => property.Name.Contains("UserId", StringComparison.OrdinalIgnoreCase), requestTypes.SelectMany(type => type.GetProperties()));
    }

    [TestMethod]
    public void PushContractCarriesProtocolDependencyAndMultiResourceVersions()
    {
        Guid dependency = Guid.NewGuid();
        var request = new PushMutationRequest(
            SyncProtocol.CurrentVersion,
            Guid.NewGuid(),
            42,
            "saveWorkout",
            [
                new ResourceVersionRequest("Workout", Guid.NewGuid(), 3),
                new ResourceVersionRequest("TrainingPlan", Guid.NewGuid(), 2),
            ],
            dependency,
            JsonDocument.Parse("{\"workout\":{\"endedAtUtc\":\"2026-08-18T12:00:00Z\"}}").RootElement.Clone());

        Assert.AreEqual(dependency, request.DependsOnMutationId);
        Assert.HasCount(2, request.Resources);
        Assert.AreEqual(3, request.Resources[0].BaseVersion);
        Assert.IsEmpty(Validate(request));
    }

    [TestMethod]
    public void PullContractKeepsBatchBoundariesAndTombstonesExplicit()
    {
        var response = new PullChangesResponse(
            SyncProtocol.CurrentVersion,
            8,
            true,
            [new SyncChangeBatchResponse(Guid.NewGuid(), 8, Guid.NewGuid(),
            [
                new SyncChangeResponse("CustomExercise", Guid.NewGuid(), 3, true, null),
                new SyncChangeResponse("Workout", Guid.NewGuid(), 2, false,
                    JsonDocument.Parse("{\"version\":2}").RootElement.Clone()),
            ])]);
        Assert.HasCount(1, response.Batches);
        Assert.HasCount(2, response.Batches[0].Changes);
        Assert.IsTrue(response.Batches[0].Changes[0].IsTombstone);
    }

    [TestMethod]
    public void NutritionExtensionKeepsExistingProtocolWindowCompatible()
    {
        Assert.AreSequenceEqual(
            ExpectedProtocolWindow,
            new[] { SyncProtocol.PreviousVersion, SyncProtocol.CurrentVersion });
        var nutrition = new ResourceVersionRequest("NutritionDay", Guid.NewGuid(), 0);
        Assert.IsEmpty(Validate(nutrition));
    }

    [TestMethod]
    public void ProtocolsGateTrainingCustomExercisesAndTheTypesAddedAfterProtocolThree()
    {
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.CustomExercise), nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.Workout),
                nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.TrainingSchedule), nameof(ResourceKind.NutritionDayTemplate),
                nameof(ResourceKind.WaterIntakeDay), nameof(ResourceKind.UserProfile),
                nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingRestSettings),
                nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.PreviousVersion).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise), nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.TrainingSchedule), nameof(ResourceKind.NutritionDayTemplate),
                nameof(ResourceKind.WaterIntakeDay), nameof(ResourceKind.UserProfile),
                nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingRestSettings),
                nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.TrainingContractVersion).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout),
                nameof(ResourceKind.CustomExercise), nameof(ResourceKind.UserProfile), nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.CategoriesRemovedVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout),
                nameof(ResourceKind.UserProfile), nameof(ResourceKind.CardioSession), nameof(ResourceKind.DailyActivityDay),
                nameof(ResourceKind.TrainingSchedule), nameof(ResourceKind.TrainingRestSettings),
                nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.UserProfileVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout),
                nameof(ResourceKind.CardioSession), nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.CardioActivityTypesVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.DailyActivityVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.SequenceScheduleVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.TrainingRestSettingsVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession), nameof(ResourceKind.SavedFood),
                nameof(ResourceKind.CardioTemplate),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.SavedFoodsVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[] { nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession), nameof(ResourceKind.CardioTemplate) },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.WorkoutHeartRateVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[] { nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession), nameof(ResourceKind.CardioTemplate) },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.UnitEnergyVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.TrainingRestSettingsVersion, nameof(ResourceKind.SavedFood)));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.SavedFoodsVersion, nameof(ResourceKind.SavedFood)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.SavedFoodsVersion, nameof(ResourceKind.Workout)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.WorkoutHeartRateVersion, nameof(ResourceKind.Workout)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.WorkoutHeartRateVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.UnitEnergyVersion, nameof(ResourceKind.Workout)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.UnitEnergyVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.ActivityAdjustmentVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.ManualCardioVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.OutdoorCardioVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.SequenceScheduleVersion, nameof(ResourceKind.TrainingRestSettings)));
        Assert.IsTrue(SyncResourceProtocol.Supports(
            SyncProtocol.TrainingRestSettingsVersion, nameof(ResourceKind.TrainingRestSettings)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.DailyActivityVersion, nameof(ResourceKind.TrainingSchedule)));
        Assert.IsTrue(SyncResourceProtocol.Supports(
            SyncProtocol.SequenceScheduleVersion, nameof(ResourceKind.TrainingSchedule)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.CardioActivityTypesVersion, nameof(ResourceKind.DailyActivityDay)));
        Assert.IsTrue(SyncResourceProtocol.Supports(
            SyncProtocol.DailyActivityVersion, nameof(ResourceKind.DailyActivityDay)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.UserProfileVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.CardioActivityTypesVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.TrainingMergeVersion, nameof(ResourceKind.UserProfile)));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.UserProfileVersion, nameof(ResourceKind.UserProfile)));
        // Protocol 16 adds only an optional field; protocol 17 the source manual of cardio sessions (#834) and protocol 18
        // their GPS fields (#823).
        Assert.AreSequenceEqual(
            new[] { nameof(ResourceKind.CardioSession), nameof(ResourceKind.CardioTemplate) },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.ActivityAdjustmentVersion - 1).ToArray());
        Assert.AreSequenceEqual(
            new[] { nameof(ResourceKind.CardioSession), nameof(ResourceKind.CardioTemplate) },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.ManualCardioVersion - 1).ToArray());
        Assert.AreSequenceEqual(
            new[] { nameof(ResourceKind.CardioSession), nameof(ResourceKind.CardioTemplate) },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.OutdoorCardioVersion - 1).ToArray());
        // Protocol 19 adds cardio interval templates (#837).
        Assert.AreSequenceEqual(
            new[] { nameof(ResourceKind.CardioTemplate) },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.CardioTemplatesVersion - 1).ToArray());
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.OutdoorCardioVersion, nameof(ResourceKind.CardioTemplate)));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.CardioTemplatesVersion, nameof(ResourceKind.CardioTemplate)));
        Assert.IsEmpty(SyncResourceProtocol.TypesNewerThan(SyncProtocol.CurrentVersion));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.PreviousVersion, nameof(ResourceKind.NutritionDay)));
    }

    [TestMethod]
    public void EveryResourceKindHasAMinimumProtocolInsideTheWindow()
    {
        string[] kinds = Enum.GetNames<ResourceKind>();
        Assert.AreSequenceEqual(kinds, SyncResourceProtocol.KnownTypes.ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreEqual(SyncProtocol.PreviousVersion, kinds.Min(SyncResourceProtocol.MinimumVersionFor));
        foreach (string kind in kinds)
        {
            int minimum = SyncResourceProtocol.MinimumVersionFor(kind);
            Assert.IsTrue(
                minimum is >= SyncProtocol.PreviousVersion and <= SyncProtocol.CurrentVersion,
                $"{kind} needs a minimum protocol between {SyncProtocol.PreviousVersion} and {SyncProtocol.CurrentVersion}.");
        }
    }

    [TestMethod]
    public void CoreProtocolNumbersMatchTheContract()
    {
        // Core cannot reference Contracts, so it repeats the numbers; they must stay equal.
        Assert.AreSequenceEqual(
            new[]
            {
                SyncProtocol.PreviousVersion, SyncProtocol.TrainingContractVersion,
                SyncProtocol.CategoriesRemovedVersion, SyncProtocol.ForeignMergeVersion,
                SyncProtocol.TrainingMergeVersion, SyncProtocol.UserProfileVersion,
                SyncProtocol.CardioActivityTypesVersion, SyncProtocol.DailyActivityVersion,
                SyncProtocol.SequenceScheduleVersion, SyncProtocol.TrainingRestSettingsVersion,
                SyncProtocol.SavedFoodsVersion, SyncProtocol.WorkoutHeartRateVersion,
                SyncProtocol.UnitEnergyVersion, SyncProtocol.ActivityAdjustmentVersion, SyncProtocol.ManualCardioVersion,
                SyncProtocol.OutdoorCardioVersion, SyncProtocol.CardioTemplatesVersion, SyncProtocol.CurrentVersion,
            },
            new[]
            {
                SyncResourceProtocol.ProtocolTwo, SyncResourceProtocol.ProtocolThree,
                SyncResourceProtocol.ProtocolFive, SyncResourceProtocol.ProtocolSix,
                SyncResourceProtocol.ProtocolSeven, SyncResourceProtocol.ProtocolEight,
                SyncResourceProtocol.ProtocolNine, SyncResourceProtocol.ProtocolTen,
                SyncResourceProtocol.ProtocolEleven, SyncResourceProtocol.ProtocolTwelve,
                SyncResourceProtocol.ProtocolThirteen, SyncResourceProtocol.ProtocolFourteen,
                SyncResourceProtocol.ProtocolFifteen, SyncResourceProtocol.ProtocolSixteen,
                SyncResourceProtocol.ProtocolSeventeen, SyncResourceProtocol.ProtocolEighteen,
                SyncResourceProtocol.ProtocolNineteen, SyncResourceProtocol.CurrentVersion,
            });
    }

    [TestMethod]
    public void UnknownResourceTypesFailClosed()
    {
        Assert.AreEqual(SyncProtocol.CurrentVersion, SyncResourceProtocol.MinimumVersionFor("WorkoutRotation"));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.TrainingContractVersion, "WorkoutRotation"));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.TrainingContractVersion, string.Empty));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.CategoriesRemovedVersion - 1, "ExerciseCategory"));
    }

    private static List<ValidationResult> Validate(object value)
    {
        var results = new List<ValidationResult>();
        Validator.TryValidateObject(value, new ValidationContext(value), results, validateAllProperties: true);
        return results;
    }
}
