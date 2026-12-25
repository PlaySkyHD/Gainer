using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Sync;

namespace Gainer.UnitTests;

[TestClass]
public sealed class SyncContractTests
{
    private static readonly string[] TypesAfterSavedFoods =
    [
        nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession),
        nameof(ResourceKind.CardioTemplate), nameof(ResourceKind.DailyRecoveryDay),
        // Protocol 22 brings sets measured in time or distance (#1189) to workouts and own exercises.
        nameof(ResourceKind.CustomExercise),
        // Protocol 23 brings breaks and earlier weekly goals (#1192) to the training schedule.
        nameof(ResourceKind.TrainingSchedule),
        nameof(ResourceKind.BodyMeasurementDay),
    ];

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
                nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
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
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.TrainingContractVersion).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout),
                nameof(ResourceKind.CustomExercise), nameof(ResourceKind.UserProfile), nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.CategoriesRemovedVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise),
                nameof(ResourceKind.UserProfile), nameof(ResourceKind.CardioSession), nameof(ResourceKind.DailyActivityDay),
                nameof(ResourceKind.TrainingSchedule), nameof(ResourceKind.TrainingRestSettings),
                nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.UserProfileVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise),
                nameof(ResourceKind.CardioSession), nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.CardioActivityTypesVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise), nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.DailyActivityDay), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.DailyActivityVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise), nameof(ResourceKind.CardioSession), nameof(ResourceKind.TrainingSchedule),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.SequenceScheduleVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise), nameof(ResourceKind.CardioSession),
                nameof(ResourceKind.TrainingRestSettings), nameof(ResourceKind.SavedFood), nameof(ResourceKind.CardioTemplate),
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
                nameof(ResourceKind.TrainingSchedule),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.TrainingRestSettingsVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            new[]
            {
                nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise), nameof(ResourceKind.CardioSession), nameof(ResourceKind.SavedFood),
                nameof(ResourceKind.CardioTemplate),
                nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.DailyRecoveryDay), nameof(ResourceKind.BodyMeasurementDay),
                nameof(ResourceKind.TrainingSchedule),
            },
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.SavedFoodsVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            TypesAfterSavedFoods,
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.WorkoutHeartRateVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            TypesAfterSavedFoods,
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
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.UnitEnergyVersion, nameof(ResourceKind.Workout)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.UnitEnergyVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.ActivityAdjustmentVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.ManualCardioVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.OutdoorCardioVersion, nameof(ResourceKind.CardioSession)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.SequenceScheduleVersion, nameof(ResourceKind.TrainingRestSettings)));
        Assert.IsTrue(SyncResourceProtocol.Supports(
            SyncProtocol.TrainingRestSettingsVersion, nameof(ResourceKind.TrainingRestSettings)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.DailyActivityVersion, nameof(ResourceKind.TrainingSchedule)));
        Assert.IsFalse(SyncResourceProtocol.Supports(
            SyncProtocol.TrainingBreaksVersion - 1, nameof(ResourceKind.TrainingSchedule)));
        Assert.IsTrue(SyncResourceProtocol.Supports(
            SyncProtocol.TrainingBreaksVersion, nameof(ResourceKind.TrainingSchedule)));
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
            TypesAfterSavedFoods,
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.ActivityAdjustmentVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            TypesAfterSavedFoods,
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.ManualCardioVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.AreSequenceEqual(
            TypesAfterSavedFoods,
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.OutdoorCardioVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        // Protocol 19 adds cardio interval templates (#837); protocol 20 the treadmill in sessions, plans and workouts.
        Assert.AreSequenceEqual(
            TypesAfterSavedFoods,
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.CardioTemplatesVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.OutdoorCardioVersion, nameof(ResourceKind.CardioTemplate)));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.CardioTemplatesVersion, nameof(ResourceKind.CardioTemplate)));
        // The treadmill (#937) comes in cardio sessions and the cardio blocks of plans and workouts.
        string[] treadmillTypes =
            [nameof(ResourceKind.TrainingPlan), nameof(ResourceKind.Workout), nameof(ResourceKind.CardioSession)];
        Assert.AreSequenceEqual(
            treadmillTypes.Append(nameof(ResourceKind.DailyRecoveryDay)).Append(nameof(ResourceKind.CustomExercise))
                .Append(nameof(ResourceKind.TrainingSchedule)).Append(nameof(ResourceKind.BodyMeasurementDay)).ToArray(),
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.TreadmillVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        foreach (string type in treadmillTypes)
        {
            Assert.IsFalse(SyncResourceProtocol.Supports(SyncProtocol.TreadmillVersion - 1, type), type);
        }
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.TreadmillVersion, nameof(ResourceKind.TrainingPlan)));
        Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.TreadmillVersion, nameof(ResourceKind.CardioSession)));
        // Recovery values from Apple Health (#1187) are a type of their own.
        string[] timedSetTypes = [nameof(ResourceKind.Workout), nameof(ResourceKind.CustomExercise)];
        Assert.AreSequenceEqual(
            timedSetTypes.Append(nameof(ResourceKind.DailyRecoveryDay)).Append(nameof(ResourceKind.TrainingSchedule))
                .Append(nameof(ResourceKind.BodyMeasurementDay)).ToArray(),
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.DailyRecoveryVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        // Sets measured in time or distance (#1189) come in workouts and own exercises; plans hold neither values nor types.
        Assert.AreSequenceEqual(
            timedSetTypes.Append(nameof(ResourceKind.TrainingSchedule)).Append(nameof(ResourceKind.BodyMeasurementDay)).ToArray(),
            SyncResourceProtocol.TypesNewerThan(SyncProtocol.TimedSetsVersion - 1).ToArray(), SequenceOrder.InAnyOrder);
        foreach (string type in timedSetTypes)
        {
            Assert.IsTrue(SyncResourceProtocol.Supports(SyncProtocol.TimedSetsVersion, type), type);
        }
        // Body measurements (#1191) are a type of their own.
        string[] bodyMeasurementTypes = [nameof(ResourceKind.BodyMeasurementDay)];
        Assert.AreSequenceEqual(
            bodyMeasurementTypes, SyncResourceProtocol.TypesNewerThan(SyncProtocol.BodyMeasurementsVersion - 1).ToArray());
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
                SyncProtocol.OutdoorCardioVersion, SyncProtocol.CardioTemplatesVersion, SyncProtocol.TreadmillVersion,
                SyncProtocol.DailyRecoveryVersion, SyncProtocol.TimedSetsVersion, SyncProtocol.TrainingBreaksVersion,
                SyncProtocol.BodyMeasurementsVersion, SyncProtocol.CurrentVersion,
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
                SyncResourceProtocol.ProtocolNineteen, SyncResourceProtocol.ProtocolTwenty,
                SyncResourceProtocol.ProtocolTwentyOne, SyncResourceProtocol.ProtocolTwentyTwo,
                SyncResourceProtocol.ProtocolTwentyThree, SyncResourceProtocol.ProtocolTwentyFour,
                SyncResourceProtocol.CurrentVersion,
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
}
