using System.Linq.Expressions;
using System.Text.Json;
using Gainer.Core.Access;
using Gainer.Core.Ai;
using Gainer.Core.Security;
using Gainer.Core.Sharing;
using Gainer.Core.BodyTracking;
using Gainer.Core.Feedback;
using Gainer.Core.Memory;
using Gainer.Core.Integrations;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Catalog;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Microsoft.EntityFrameworkCore.Metadata;
using Microsoft.EntityFrameworkCore.ChangeTracking;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Provides the single transactional boundary for identity and application data.</summary>
public class AppDbContext(DbContextOptions<AppDbContext> options, IUserContext userContext)
    : IdentityDbContext<AppUser, IdentityRole<Guid>, Guid>(options)
{
    private const string PositionNonNegativeCheck = "\"Position\" >= 0";
    private const string IntegerArray = "integer[]";
    private const string NameNotBlankCheck = "length(trim(\"Name\")) > 0";
    private const string ByteaColumnType = "bytea";
    private const string JsonbColumnType = "jsonb";
    private static readonly JsonSerializerOptions PhaseJsonOptions = new(JsonSerializerDefaults.Web);

    /// <summary>Hash-only metadata for pending account invitations.</summary>
    public DbSet<AccountInvitation> AccountInvitations => Set<AccountInvitation>();

    /// <summary>Signed-in mobile installations and their refresh tokens.</summary>
    public DbSet<DeviceSession> DeviceSessions => Set<DeviceSession>();

    /// <summary>Refresh tokens discarded by grace-period retries; presenting one revokes its session.</summary>
    public DbSet<DeviceSessionDiscardedToken> DeviceSessionDiscardedTokens => Set<DeviceSessionDiscardedToken>();

    /// <summary>Hash-only markers of app sessions whose account was deleted.</summary>
    public DbSet<DeletedAccountSession> DeletedAccountSessions => Set<DeletedAccountSession>();

    public DbSet<BodyGoal> BodyGoals => Set<BodyGoal>();

    public DbSet<DailyCheckIn> DailyCheckIns => Set<DailyCheckIn>();

    public DbSet<NutritionDay> NutritionDays => Set<NutritionDay>();

    public DbSet<NutritionEntry> NutritionEntries => Set<NutritionEntry>();

    public DbSet<ReusableMeal> ReusableMeals => Set<ReusableMeal>();

    public DbSet<ReusableMealComponent> ReusableMealComponents => Set<ReusableMealComponent>();

    /// <summary>Own and bookmarked catalog foods of the users.</summary>
    public DbSet<SavedFood> SavedFoods => Set<SavedFood>();

    public DbSet<SavedFoodPortion> SavedFoodPortions => Set<SavedFoodPortion>();

    public DbSet<SavedFoodBarcode> SavedFoodBarcodes => Set<SavedFoodBarcode>();

    public DbSet<NutritionDayTemplate> NutritionDayTemplates => Set<NutritionDayTemplate>();

    public DbSet<NutritionDayTemplateEntry> NutritionDayTemplateEntries => Set<NutritionDayTemplateEntry>();

    public DbSet<WaterIntakeDay> WaterIntakeDays => Set<WaterIntakeDay>();

    /// <summary>Daily activity totals (steps, active energy) from Apple Health, one row per local day.</summary>
    public DbSet<DailyActivityDay> DailyActivityDays => Set<DailyActivityDay>();

    /// <summary>Daily recovery values from Apple Health, one row per user and local day.</summary>
    public DbSet<DailyRecoveryDay> DailyRecoveryDays => Set<DailyRecoveryDay>();
    public DbSet<BodyMeasurementDay> BodyMeasurementDays => Set<BodyMeasurementDay>();

    public DbSet<UserProfile> UserProfiles => Set<UserProfile>();

    /// <summary>Rest timer presets for warm-up and normal sets, one row per user.</summary>
    public DbSet<TrainingRestSettings> TrainingRestSettings => Set<TrainingRestSettings>();

    public DbSet<NutritionTargetSchedule> NutritionTargetSchedules => Set<NutritionTargetSchedule>();

    public DbSet<NutritionTargetVersion> NutritionTargetVersions => Set<NutritionTargetVersion>();

    public DbSet<Exercise> Exercises => Set<Exercise>();

    public DbSet<MobilityExercise> MobilityExercises => Set<MobilityExercise>();

    public DbSet<TrainingPlan> TrainingPlans => Set<TrainingPlan>();

    public DbSet<TrainingPlanEntry> TrainingPlanEntries => Set<TrainingPlanEntry>();

    public DbSet<TrainingPlanCardioBlock> TrainingPlanCardioBlocks => Set<TrainingPlanCardioBlock>();

    public DbSet<TrainingSchedule> TrainingSchedules => Set<TrainingSchedule>();

    public DbSet<TrainingScheduleSlot> TrainingScheduleSlots => Set<TrainingScheduleSlot>();

    public DbSet<TrainingScheduleShift> TrainingScheduleShifts => Set<TrainingScheduleShift>();

    public DbSet<TrainingScheduleDeviation> TrainingScheduleExceptions => Set<TrainingScheduleDeviation>();

    public DbSet<TrainingScheduleBreak> TrainingScheduleBreaks => Set<TrainingScheduleBreak>();

    public DbSet<TrainingScheduleGoalPeriod> TrainingScheduleGoalPeriods => Set<TrainingScheduleGoalPeriod>();

    public DbSet<Workout> Workouts => Set<Workout>();

    public DbSet<CardioSession> CardioSessions => Set<CardioSession>();

    public DbSet<CardioTrack> CardioTracks => Set<CardioTrack>();

    /// <summary>Own cardio interval templates; built-in templates are not stored.</summary>
    public DbSet<CardioTemplate> CardioTemplates => Set<CardioTemplate>();

    public DbSet<StravaConnection> StravaConnections => Set<StravaConnection>();

    public DbSet<StravaExport> StravaExports => Set<StravaExport>();

    /// <summary>Facts about the user that connected assistants keep with the user's consent.</summary>
    public DbSet<UserMemoryEntry> UserMemoryEntries => Set<UserMemoryEntry>();

    /// <summary>Feedback of the users to the operators; admins read it across accounts.</summary>
    public DbSet<FeedbackEntry> FeedbackEntries => Set<FeedbackEntry>();

    /// <summary>Read-only snapshots the users published under a public link; only the token hash is stored.</summary>
    public DbSet<ShareLink> ShareLinks => Set<ShareLink>();

    /// <summary>Gets the consent of users to AI evaluation by OpenAI.</summary>
    public DbSet<AiConsent> AiConsents => Set<AiConsent>();

    /// <summary>Gets the consent of users to the processing of their health data and its revocation.</summary>
    public DbSet<HealthConsent> HealthConsents => Set<HealthConsent>();

    /// <summary>Gets the marks of locked accounts that asked for deletion.</summary>
    public DbSet<AccountDeletionRequest> AccountDeletionRequests => Set<AccountDeletionRequest>();

    public DbSet<WorkoutExercise> WorkoutExercises => Set<WorkoutExercise>();

    public DbSet<WorkoutSet> WorkoutSets => Set<WorkoutSet>();

    public DbSet<WorkoutMobilityEntry> WorkoutMobilityEntries => Set<WorkoutMobilityEntry>();

    public DbSet<WorkoutCardioBlock> WorkoutCardioBlocks => Set<WorkoutCardioBlock>();

    public DbSet<SyncClient> SyncClients => Set<SyncClient>();

    public DbSet<SyncHandover> SyncHandovers => Set<SyncHandover>();

    public DbSet<UserSyncState> UserSyncStates => Set<UserSyncState>();

    public DbSet<ProcessedMutation> ProcessedMutations => Set<ProcessedMutation>();

    public DbSet<ChangeBatch> ChangeBatches => Set<ChangeBatch>();

    public DbSet<ChangeItem> ChangeItems => Set<ChangeItem>();

    private Guid CurrentUserId => userContext.UserId ?? Guid.Empty;

    /// <summary>Columns shared by diary entries and day template entries.</summary>
    private static void ConfigureEntryValues<TEntry>(
        EntityTypeBuilder<TEntry> entry)
        where TEntry : NutritionEntryValues
    {
        entry.HasKey(item => item.Id);
        entry.Property(item => item.Meal).HasConversion<string>().HasMaxLength(16);
        entry.Property(item => item.ProductName).HasMaxLength(200).IsRequired();
        entry.Property(item => item.Brand).HasMaxLength(160);
        entry.Property(item => item.Provider).HasMaxLength(NutritionLimits.MaxSourceProviderLength);
        entry.Property(item => item.Barcode).HasMaxLength(64);
        foreach (Expression<Func<TEntry, decimal?>> column in new Expression<Func<TEntry, decimal?>>[]
                 {
                     item => item.ProteinGrams, item => item.CarbohydrateGrams, item => item.FatGrams, item => item.SaltGrams,
                     item => item.ProteinGramsPerBasis, item => item.CarbohydrateGramsPerBasis, item => item.FatGramsPerBasis,
                     item => item.SaltGramsPerBasis, item => item.FiberGrams, item => item.FiberGramsPerBasis, item => item.PieceGrams,
                 })
        {
            entry.Property(column).HasPrecision(9, 2);
        }
        entry.Property(item => item.AmountGrams).HasPrecision(9, 2);
        entry.Property(item => item.Kilocalories).HasPrecision(9, 2);
        entry.Property(item => item.BasisGrams).HasPrecision(9, 2);
        entry.Property(item => item.KilocaloriesPerBasis).HasPrecision(9, 2);
        entry.Property(item => item.PieceCount).HasPrecision(7, 2);
        entry.Property(item => item.CaffeineMilligrams).HasPrecision(12, 2);
        entry.Property(item => item.CaffeineMilligramsPerBasis).HasPrecision(12, 2);
    }

    /// <summary>Energy of a training unit (#820): a known method exactly when energy is stored, energy 0 to 20,000.</summary>
    private static void AddEnergyChecks<TEntity>(TableBuilder<TEntity> table, string tableName)
        where TEntity : class
    {
        table.HasCheckConstraint(
            $"CK_{tableName}_energy_method",
            $"\"EnergyMethod\" IS NULL OR \"EnergyMethod\" IN ({string.Join(", ", UnitEnergyMethods.Known.Select(method => $"'{method}'"))})");
        table.HasCheckConstraint(
            $"CK_{tableName}_energy_method_with_energy",
            "(\"EnergyKcal\" IS NULL) = (\"EnergyMethod\" IS NULL)");
        table.HasCheckConstraint(
            $"CK_{tableName}_energy_range",
            $"\"EnergyKcal\" IS NULL OR \"EnergyKcal\" BETWEEN 0 AND {UnitEnergy.MaximumKcal}");
    }

    /// <inheritdoc />
    protected override void OnModelCreating(ModelBuilder builder)
    {
        base.OnModelCreating(builder);
        ConfigureIdentity(builder);
        ConfigureBodyTracking(builder);
        ConfigureUserProfile(builder);
        ConfigureNutrition(builder);
        ConfigureSavedFoods(builder);
        ConfigureTraining(builder);
        ConfigureTrainingRestSettings(builder);
        ConfigureCardioTemplates(builder);
        ConfigureSync(builder);
        ConfigureIntegrations(builder);
        ConfigureMemory(builder);
        ConfigureFeedback(builder);
        ConfigureShareLinks(builder);
        ConfigureAiConsent(builder);
        ConfigureHealthConsent(builder);
        ApplyStorageConventions(builder.Model);
        ApplyUserQueryFilters(builder);
    }

    /// <summary>One row per user with consent; revoking deletes it, deleting the user removes it.</summary>
    private static void ConfigureAiConsent(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<AiConsent>(consent =>
        {
            consent.ToTable("ai_consents", DatabaseSchemas.Ai, table =>
                table.HasCheckConstraint("CK_ai_consents_version", "\"Version\" > 0"));
            consent.HasKey(item => item.UserId);
            consent.Property(item => item.UserId).ValueGeneratedNever();
            consent.HasOne<AppUser>()
                .WithOne()
                .HasForeignKey<AiConsent>(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    /// <summary>
    /// One consent row per user who consented or revoked, and one mark per locked account that asked for deletion;
    /// deleting the user removes both.
    /// </summary>
    private static void ConfigureHealthConsent(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<HealthConsent>(consent =>
        {
            consent.ToTable("health_consents", DatabaseSchemas.Identity, table =>
                table.HasCheckConstraint(
                    "CK_health_consents_version",
                    "\"Version\" IS NULL OR \"Version\" > 0"));
            consent.HasKey(item => item.UserId);
            consent.Property(item => item.UserId).ValueGeneratedNever();
            consent.HasOne<AppUser>()
                .WithOne()
                .HasForeignKey<HealthConsent>(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
        modelBuilder.Entity<AccountDeletionRequest>(request =>
        {
            request.ToTable("account_deletion_requests", DatabaseSchemas.Identity);
            request.HasKey(item => item.UserId);
            request.Property(item => item.UserId).ValueGeneratedNever();
            request.Property(item => item.Reason).HasConversion<string>().HasMaxLength(32);
            request.HasOne<AppUser>()
                .WithOne()
                .HasForeignKey<AccountDeletionRequest>(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureFeedback(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<FeedbackEntry>(feedback =>
        {
            feedback.ToTable("feedback", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_feedback_category", "\"Category\" IN ('Bug', 'Wish', 'Question')");
                table.HasCheckConstraint("CK_feedback_source", "\"Source\" IN ('App', 'Mcp')");
                table.HasCheckConstraint(
                    "CK_feedback_status",
                    "\"Status\" IN ('New', 'Seen', 'Adopted', 'Discarded')");
                table.HasCheckConstraint(
                    "CK_feedback_text",
                    $"length(trim(\"Text\")) > 0 AND length(\"Text\") <= {FeedbackRules.MaxTextLength}");
                table.HasCheckConstraint(
                    "CK_feedback_area",
                    $"\"Area\" IS NULL OR length(\"Area\") <= {FeedbackRules.MaxAreaLength}");
                table.HasCheckConstraint(
                    "CK_feedback_client",
                    $"\"Client\" IS NULL OR length(\"Client\") <= {FeedbackRules.MaxClientLength}");
            });
            feedback.HasKey(item => item.Id);
            feedback.Property(item => item.Id).ValueGeneratedNever();
            feedback.Property(item => item.Category).HasConversion<string>().HasMaxLength(16);
            feedback.Property(item => item.Source).HasConversion<string>().HasMaxLength(8);
            feedback.Property(item => item.Status).HasConversion<string>().HasMaxLength(16);
            feedback.Property(item => item.Area).HasMaxLength(FeedbackRules.MaxAreaLength);
            feedback.Property(item => item.Client).HasMaxLength(FeedbackRules.MaxClientLength);
            feedback.Property(item => item.Text).HasMaxLength(FeedbackRules.MaxTextLength).IsRequired();
            feedback.HasIndex(item => new { item.Status, item.CreatedAtUtc });
            feedback.HasIndex(item => new { item.UserId, item.CreatedAtUtc });
            feedback.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureShareLinks(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<ShareLink>(link =>
        {
            link.ToTable("share_links", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_share_links_kind", "\"Kind\" IN ('Workout', 'Day', 'Week', 'Month', 'Cardio')");
                table.HasCheckConstraint(
                    "CK_share_links_target",
                    "(\"Kind\" = 'Workout' AND \"WorkoutId\" IS NOT NULL AND \"LocalDate\" IS NULL AND \"CardioSessionId\" IS NULL) OR " +
                    "(\"Kind\" IN ('Day', 'Week', 'Month') AND \"LocalDate\" IS NOT NULL AND \"WorkoutId\" IS NULL AND \"CardioSessionId\" IS NULL) OR " +
                    "(\"Kind\" = 'Cardio' AND \"CardioSessionId\" IS NOT NULL AND \"WorkoutId\" IS NULL AND \"LocalDate\" IS NULL)");
                table.HasCheckConstraint(
                    "CK_share_links_period",
                    "(\"Kind\" <> 'Week' OR extract(isodow FROM \"LocalDate\") = 1) AND " +
                    "(\"Kind\" <> 'Month' OR extract(day FROM \"LocalDate\") = 1)");
                table.HasCheckConstraint("CK_share_links_meals", "\"Kind\" NOT IN ('Workout', 'Cardio') OR NOT \"IncludeMeals\"");
                table.HasCheckConstraint("CK_share_links_body_weight", "\"Kind\" <> 'Cardio' OR NOT \"IncludeBodyWeight\"");
                table.HasCheckConstraint(
                    "CK_share_links_notes", "\"Kind\" IN ('Workout', 'Day', 'Cardio') OR NOT \"IncludeNotes\"");
                table.HasCheckConstraint(
                    "CK_share_links_heart_rate", "\"Kind\" IN ('Workout', 'Day', 'Cardio') OR NOT \"IncludeHeartRate\"");
                table.HasCheckConstraint("CK_share_links_token_hash", "octet_length(\"TokenHash\") = 32");
                table.HasCheckConstraint(
                    "CK_share_links_title",
                    $"length(trim(\"Title\")) > 0 AND length(\"Title\") <= {ShareLinkRules.MaxTitleLength}");
                table.HasCheckConstraint(
                    "CK_share_links_display_name",
                    "\"DisplayName\" IS NULL OR " +
                    $"(length(trim(\"DisplayName\")) > 0 AND length(\"DisplayName\") <= {ShareLinkRules.MaxDisplayNameLength})");
                table.HasCheckConstraint(
                    "CK_share_links_expiry",
                    "\"ExpiresAtUtc\" IS NULL OR \"ExpiresAtUtc\" > \"CreatedAtUtc\"");
            });
            link.HasKey(item => item.Id);
            link.Property(item => item.Id).ValueGeneratedNever();
            link.Property(item => item.TokenHash).IsRequired();
            link.Property(item => item.Kind).HasConversion<string>().HasMaxLength(16);
            link.Property(item => item.Title).HasMaxLength(ShareLinkRules.MaxTitleLength).IsRequired();
            link.Property(item => item.DisplayName).HasMaxLength(ShareLinkRules.MaxDisplayNameLength);
            link.Property(item => item.Snapshot).HasColumnType(JsonbColumnType).IsRequired();
            link.HasIndex(item => item.TokenHash).IsUnique();
            link.HasIndex(item => new { item.UserId, item.CreatedAtUtc });
            link.HasIndex(item => item.ExpiresAtUtc);
            link.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureMemory(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<UserMemoryEntry>(memory =>
        {
            memory.ToTable("user_memory_entries", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint(
                    "CK_user_memory_entries_category",
                    "\"Category\" IN ('Health', 'Equipment', 'Availability', 'Experience', 'ExercisePreference', 'Sport', 'Nutrition', 'Supplements', 'Goal', 'Observation', 'Other')");
                table.HasCheckConstraint(
                    "CK_user_memory_entries_text",
                    $"length(trim(\"Text\")) > 0 AND length(\"Text\") <= {UserMemoryRules.MaxTextLength}");
            });
            memory.HasKey(item => item.Id);
            memory.Property(item => item.Id).ValueGeneratedNever();
            memory.Property(item => item.Category).HasConversion<string>().HasMaxLength(24);
            memory.Property(item => item.Text).HasMaxLength(UserMemoryRules.MaxTextLength).IsRequired();
            memory.HasIndex(item => new { item.UserId, item.Category });
            memory.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    /// <summary>
    /// One row of rest presets per user; the limits repeat <see cref="TrainingRestSettingsLimits"/> as check constraints.
    /// </summary>
    private static void ConfigureTrainingRestSettings(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<TrainingRestSettings>(settings =>
        {
            settings.ToTable("training_rest_settings", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint(
                    "CK_training_rest_settings_warmup_rest",
                    $"\"WarmupRestSeconds\" >= {TrainingRestSettingsLimits.MinSeconds} AND \"WarmupRestSeconds\" <= {TrainingRestSettingsLimits.MaxSeconds}");
                table.HasCheckConstraint(
                    "CK_training_rest_settings_normal_rest",
                    $"\"NormalRestSeconds\" >= {TrainingRestSettingsLimits.MinSeconds} AND \"NormalRestSeconds\" <= {TrainingRestSettingsLimits.MaxSeconds}");
            });
            settings.HasKey(item => item.Id);
            settings.Property(item => item.Version).IsConcurrencyToken();
            // Rows from before the training presets get both switches on, the default of an unsaved account. The
            // sentinel true makes EF send an explicit false on insert instead of leaving it to the database default.
            settings.Property(item => item.SuggestionsAsPreviousValues).HasDefaultValue(true).HasSentinel(true);
            settings.Property(item => item.ShowSuggestionHint).HasDefaultValue(true).HasSentinel(true);
            settings.HasIndex(item => item.UserId).IsUnique();
            settings.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });
    }

    /// <summary>
    /// Own cardio interval templates. The phases are one value (jsonb) like the phases of a cardio session; the handler
    /// validates them, the checks guard name and version.
    /// </summary>
    private static void ConfigureCardioTemplates(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<CardioTemplate>(template =>
        {
            template.ToTable("cardio_templates", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_cardio_templates_name", NameNotBlankCheck);
                table.HasCheckConstraint("CK_cardio_templates_version", "\"Version\" > 0");
            });
            template.HasKey(item => item.Id);
            template.Property(item => item.Name).HasMaxLength(CardioTemplateLimits.MaxNameLength).IsRequired();
            template.Property(item => item.Phases)
                .HasColumnType(JsonbColumnType)
                .HasConversion(
                    phases => JsonSerializer.Serialize(phases, PhaseJsonOptions),
                    json => JsonSerializer.Deserialize<CardioTemplatePhase[]>(json, PhaseJsonOptions) ?? Array.Empty<CardioTemplatePhase>(),
                    new ValueComparer<IReadOnlyList<CardioTemplatePhase>>(
                        (left, right) => left!.SequenceEqual(right!),
                        phases => phases.Aggregate(0, (hash, phase) => HashCode.Combine(hash, phase)),
                        phases => phases.ToArray()))
                .IsRequired();
            template.Property(item => item.Version).IsConcurrencyToken();
            template.HasIndex(item => new { item.UserId, item.CreatedAtUtc });
            template.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });
    }

    /// <summary>
    /// Saved foods with their portions and barcodes. Children carry the user and reference the food by user and id, as
    /// meal components do. The barcode index serves the lookup; uniqueness among active foods is checked by the handler
    /// under the user's sync lock, because archived foods keep their barcodes.
    /// </summary>
    private static void ConfigureSavedFoods(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<SavedFood>(food =>
        {
            food.ToTable("saved_foods", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_saved_foods_name", NameNotBlankCheck);
                table.HasCheckConstraint("CK_saved_foods_status", "\"Status\" IN ('Active', 'Archived')");
                table.HasCheckConstraint("CK_saved_foods_origin", "\"Origin\" IN ('Own', 'Bls', 'OpenFoodFacts')");
                table.HasCheckConstraint(
                    "CK_saved_foods_kcal",
                    $"\"KilocaloriesPer100Grams\" >= 0 AND \"KilocaloriesPer100Grams\" <= {NutritionLimits.MaxSavedFoodKilocaloriesPer100Grams}");
                table.HasCheckConstraint("CK_saved_foods_macros", "(\"ProteinGramsPer100Grams\" IS NULL OR \"ProteinGramsPer100Grams\" >= 0) AND (\"CarbohydrateGramsPer100Grams\" IS NULL OR \"CarbohydrateGramsPer100Grams\" >= 0) AND (\"FatGramsPer100Grams\" IS NULL OR \"FatGramsPer100Grams\" >= 0)");
            });
            food.HasKey(item => item.Id);
            food.HasAlternateKey(item => new { item.UserId, item.Id });
            food.Property(item => item.Origin).HasConversion<string>().HasMaxLength(16);
            food.Property(item => item.SourceProvider).HasMaxLength(NutritionLimits.MaxSavedFoodSourceProviderLength);
            food.Property(item => item.SourceCode).HasMaxLength(NutritionLimits.SavedFoodBlsCodeLength);
            food.Property(item => item.Name).HasMaxLength(NutritionLimits.MaxSavedFoodNameLength).IsRequired();
            food.Property(item => item.Brand).HasMaxLength(NutritionLimits.MaxSavedFoodBrandLength);
            food.Property(item => item.Category).HasConversion<string>().HasMaxLength(32);
            food.Property(item => item.Status).HasConversion<string>().HasMaxLength(16);
            food.Property(item => item.KilocaloriesPer100Grams).HasPrecision(10, 2);
            food.Property(item => item.ProteinGramsPer100Grams).HasPrecision(10, 2);
            food.Property(item => item.CarbohydrateGramsPer100Grams).HasPrecision(10, 2);
            food.Property(item => item.FatGramsPer100Grams).HasPrecision(10, 2);
            food.Property(item => item.SaltGramsPer100Grams).HasPrecision(10, 2);
            food.Property(item => item.FiberGramsPer100Grams).HasPrecision(10, 2);
            food.Property(item => item.CaffeineMilligramsPer100Grams).HasPrecision(12, 2);
            food.Property(item => item.Version).IsConcurrencyToken();
            food.HasIndex(item => new { item.UserId, item.Status });
            food.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<SavedFoodPortion>(portion =>
        {
            portion.ToTable("saved_food_portions", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_saved_food_portions_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_saved_food_portions_label", "length(trim(\"Label\")) > 0");
                table.HasCheckConstraint("CK_saved_food_portions_grams", "\"Grams\" > 0");
            });
            portion.HasKey(item => new { item.UserId, item.SavedFoodId, item.Position });
            portion.Property(item => item.Label).HasMaxLength(NutritionLimits.MaxSavedFoodPortionLabelLength).IsRequired();
            portion.Property(item => item.Grams).HasPrecision(9, 2);
            portion.HasOne(item => item.SavedFood)
                .WithMany(food => food.Portions)
                .HasForeignKey(item => new { item.UserId, item.SavedFoodId })
                .HasPrincipalKey(food => new { food.UserId, food.Id })
                .OnDelete(DeleteBehavior.Cascade);
            portion.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<SavedFoodBarcode>(barcode =>
        {
            barcode.ToTable("saved_food_barcodes", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_saved_food_barcodes_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_saved_food_barcodes_digits", "\"Barcode\" ~ '^[0-9]{4,32}$'");
            });
            barcode.HasKey(item => new { item.UserId, item.SavedFoodId, item.Position });
            barcode.Property(item => item.Barcode).HasMaxLength(32).IsRequired();
            barcode.HasIndex(item => new { item.UserId, item.Barcode });
            barcode.HasOne(item => item.SavedFood)
                .WithMany(food => food.Barcodes)
                .HasForeignKey(item => new { item.UserId, item.SavedFoodId })
                .HasPrincipalKey(food => new { food.UserId, food.Id })
                .OnDelete(DeleteBehavior.Cascade);
            barcode.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });
    }

    /// <summary>One profile per user; the limits repeat <see cref="UserProfileLimits"/> as check constraints.</summary>
    private static void ConfigureUserProfile(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<UserProfile>(profile =>
        {
            profile.ToTable("user_profiles", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint(
                    "CK_user_profiles_birth_date",
                    $"\"BirthDate\" IS NULL OR \"BirthDate\" >= DATE '{UserProfileLimits.MinBirthYear}-01-01'");
                table.HasCheckConstraint(
                    "CK_user_profiles_height",
                    $"\"HeightCm\" IS NULL OR (\"HeightCm\" >= {UserProfileLimits.MinHeightCm} AND \"HeightCm\" <= {UserProfileLimits.MaxHeightCm})");
                table.HasCheckConstraint(
                    "CK_user_profiles_max_heart_rate",
                    $"\"MaxHeartRateBpm\" IS NULL OR (\"MaxHeartRateBpm\" >= {UserProfileLimits.MinMaxHeartRateBpm} AND \"MaxHeartRateBpm\" <= {UserProfileLimits.MaxMaxHeartRateBpm})");
                table.HasCheckConstraint(
                    "CK_user_profiles_resting_heart_rate",
                    $"\"RestingHeartRateBpm\" IS NULL OR (\"RestingHeartRateBpm\" >= {UserProfileLimits.MinRestingHeartRateBpm} AND \"RestingHeartRateBpm\" <= {UserProfileLimits.MaxRestingHeartRateBpm})");
                table.HasCheckConstraint("CK_user_profiles_sex", "\"Sex\" IS NULL OR \"Sex\" IN ('Male', 'Female')");
                table.HasCheckConstraint(
                    "CK_user_profiles_weight_unit",
                    "\"WeightUnit\" IS NULL OR \"WeightUnit\" IN ('Kg', 'Lb')");
                table.HasCheckConstraint(
                    "CK_user_profiles_caffeine_half_life",
                    "\"CaffeineHalfLifeHours\" IS NULL OR (\"CaffeineHalfLifeHours\" >= 1.5 AND \"CaffeineHalfLifeHours\" <= 10 AND mod(\"CaffeineHalfLifeHours\" * 2, 1) = 0)");
                table.HasCheckConstraint(
                    "CK_user_profiles_caffeine_bedtime",
                    "\"CaffeineBedtime\" IS NULL OR extract(second from \"CaffeineBedtime\") = 0");
                table.HasCheckConstraint(
                    "CK_user_profiles_caffeine_tolerance",
                    $"\"CaffeineToleranceMilligrams\" IS NULL OR (\"CaffeineToleranceMilligrams\" >= 0 AND \"CaffeineToleranceMilligrams\" <= {UserProfileLimits.MaxCaffeineToleranceMilligrams} AND \"CaffeineToleranceMilligrams\" % {UserProfileLimits.CaffeineToleranceStepMilligrams} = 0)");
                table.HasCheckConstraint(
                    "CK_user_profiles_initialized_fields",
                    $"\"InitializedFields\" >= 0 AND \"InitializedFields\" <= {(int)UserProfileLimits.AllFields}");
            });
            profile.HasKey(item => item.Id);
            profile.Property(item => item.HeightCm).HasPrecision(4, 1);
            profile.Property(item => item.CaffeineHalfLifeHours).HasPrecision(3, 1);
            profile.Property(item => item.Sex).HasConversion<string>().HasMaxLength(8);
            profile.Property(item => item.WeightUnit).HasConversion<string>().HasMaxLength(8);
            profile.Property(item => item.Version).IsConcurrencyToken();
            profile.HasIndex(item => item.UserId).IsUnique();
            profile.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureIntegrations(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<StravaConnection>(connection =>
        {
            connection.ToTable("strava_connections", DatabaseSchemas.Integrations, table =>
                table.HasCheckConstraint("CK_strava_connections_athlete", "\"AthleteId\" > 0"));
            connection.HasKey(item => item.UserId);
            connection.Property(item => item.UserId).ValueGeneratedNever();
            connection.Property(item => item.AthleteName).HasMaxLength(200);
            connection.Property(item => item.Scope).HasMaxLength(200).IsRequired();
            connection.Property(item => item.ProtectedAccessToken).HasMaxLength(4_000).IsRequired();
            connection.Property(item => item.ProtectedRefreshToken).HasMaxLength(4_000).IsRequired();
            connection.HasOne<AppUser>()
                .WithOne()
                .HasForeignKey<StravaConnection>(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<StravaExport>(export =>
        {
            export.ToTable("strava_exports", DatabaseSchemas.Integrations, table =>
            {
                table.HasCheckConstraint("CK_strava_exports_kind", "\"Kind\" IN ('Cardio', 'Strength')");
                table.HasCheckConstraint(
                    "CK_strava_exports_status",
                    "\"Status\" IN ('Pending', 'Processing', 'Completed', 'Failed')");
                table.HasCheckConstraint("CK_strava_exports_attempts", "\"Attempts\" >= 0");
            });
            export.HasKey(item => item.Id);
            export.Property(item => item.Id).ValueGeneratedNever();
            export.Property(item => item.UserId).ValueGeneratedNever();
            export.Property(item => item.Kind).HasConversion<string>().HasMaxLength(16);
            export.Property(item => item.Status).HasConversion<string>().HasMaxLength(16);
            export.Property(item => item.LastErrorCode).HasMaxLength(64);
            export.HasIndex(item => new { item.UserId, item.Kind, item.ResourceId, item.AthleteId }).IsUnique();
            export.HasIndex(item => new { item.UserId, item.Status, item.NextAttemptAtUtc });
            export.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureSync(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<SyncClient>(client =>
        {
            client.ToTable("clients", DatabaseSchemas.Sync, table =>
            {
                table.HasCheckConstraint("CK_sync_clients_name", "length(trim(\"DisplayName\")) > 0");
                table.HasCheckConstraint("CK_sync_clients_protocol", "\"ProtocolVersion\" > 0");
            });
            client.HasKey(item => new { item.UserId, item.Id });
            client.Property(item => item.UserId).ValueGeneratedNever();
            client.Property(item => item.Id).ValueGeneratedNever();
            client.Property(item => item.DisplayName).HasMaxLength(100).IsRequired();
            client.HasIndex(item => item.Id);
            client.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<UserSyncState>(state =>
        {
            state.ToTable("user_state", DatabaseSchemas.Sync, table =>
                table.HasCheckConstraint("CK_sync_user_state_revision", "\"CurrentRevision\" >= 0"));
            state.HasKey(item => item.UserId);
            state.Property(item => item.UserId).ValueGeneratedNever();
            state.Property(item => item.Version).IsConcurrencyToken();
            state.HasOne<AppUser>().WithOne().HasForeignKey<UserSyncState>(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
            state.HasOne<SyncClient>().WithMany()
                .HasForeignKey(item => new { item.UserId, item.ActiveClientId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<SyncHandover>(handover =>
        {
            handover.ToTable("handovers", DatabaseSchemas.Sync, table =>
            {
                table.HasCheckConstraint("CK_sync_handovers_revision", "\"FrozenRevision\" >= 0");
                table.HasCheckConstraint("CK_sync_handovers_code_hash", "octet_length(\"CodeHash\") = 32");
                table.HasCheckConstraint("CK_sync_handovers_status", "\"Status\" IN ('Pending', 'Completed', 'Cancelled', 'Expired')");
            });
            handover.HasKey(item => new { item.UserId, item.Id });
            handover.Property(item => item.UserId).ValueGeneratedNever();
            handover.Property(item => item.Id).ValueGeneratedNever();
            handover.Property(item => item.RequestId).ValueGeneratedNever();
            handover.Property(item => item.CodeHash).HasColumnType(ByteaColumnType).IsRequired();
            handover.Property(item => item.ProtectedCode).HasMaxLength(4096);
            handover.Property(item => item.Status).HasMaxLength(16).IsRequired();
            handover.HasIndex(item => new { item.UserId, item.RequestId }).IsUnique();
            handover.HasIndex(item => item.UserId).IsUnique().HasFilter("\"Status\" = 'Pending'");
            handover.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
            handover.HasOne<SyncClient>().WithMany()
                .HasForeignKey(item => new { item.UserId, item.SourceClientId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
            handover.HasOne<SyncClient>().WithMany()
                .HasForeignKey(item => new { item.UserId, item.TargetClientId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<ProcessedMutation>(mutation =>
        {
            mutation.ToTable("processed_mutations", DatabaseSchemas.Sync, table =>
            {
                table.HasCheckConstraint("CK_processed_mutations_sequence", "\"ClientSequence\" > 0");
                table.HasCheckConstraint("CK_processed_mutations_hash", "octet_length(\"ContentHash\") = 32");
                table.HasCheckConstraint("CK_processed_mutations_revision", "\"Revision\" > 0");
            });
            mutation.HasKey(item => new { item.UserId, item.MutationId });
            mutation.Property(item => item.UserId).ValueGeneratedNever();
            mutation.Property(item => item.MutationId).ValueGeneratedNever();
            mutation.Property(item => item.ContentHash).HasColumnType(ByteaColumnType);
            mutation.Property(item => item.ResultJson).HasColumnType(JsonbColumnType).IsRequired();
            mutation.HasIndex(item => new { item.UserId, item.ClientId, item.ClientSequence }).IsUnique();
            mutation.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
            mutation.HasOne<SyncClient>().WithMany()
                .HasForeignKey(item => new { item.UserId, item.ClientId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<ChangeBatch>(batch =>
        {
            batch.ToTable("change_batches", DatabaseSchemas.Sync, table =>
                table.HasCheckConstraint("CK_change_batches_revision", "\"Revision\" > 0"));
            batch.HasKey(item => item.Id);
            batch.HasAlternateKey(item => new { item.UserId, item.Id });
            batch.Property(item => item.UserId).ValueGeneratedNever();
            batch.HasIndex(item => new { item.UserId, item.Revision }).IsUnique();
            batch.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
            batch.HasOne<ProcessedMutation>().WithOne()
                .HasForeignKey<ChangeBatch>(item => new { item.UserId, item.MutationId })
                .HasPrincipalKey<ProcessedMutation>(item => new { item.UserId, item.MutationId })
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<ChangeItem>(item =>
        {
            item.ToTable("change_items", DatabaseSchemas.Sync, table =>
            {
                table.HasCheckConstraint("CK_change_items_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_change_items_resource_type", "length(trim(\"ResourceType\")) > 0");
                table.HasCheckConstraint("CK_change_items_resource_version", "\"ResourceVersion\" > 0");
                table.HasCheckConstraint(
                    "CK_change_items_payload",
                    "(\"IsTombstone\" = TRUE AND \"SnapshotJson\" IS NULL) OR " +
                    "(\"IsTombstone\" = FALSE AND \"SnapshotJson\" IS NOT NULL)");
            });
            item.HasKey(value => value.Id);
            item.Property(value => value.UserId).ValueGeneratedNever();
            item.Property(value => value.ResourceType).HasMaxLength(64).IsRequired();
            item.Property(value => value.SnapshotJson).HasColumnType(JsonbColumnType);
            item.HasIndex(value => new { value.BatchId, value.Position }).IsUnique();
            item.HasIndex(value => new { value.UserId, value.ResourceType, value.ResourceId });
            item.HasOne<ChangeBatch>().WithMany()
                .HasForeignKey(value => new { value.UserId, value.BatchId })
                .HasPrincipalKey(value => new { value.UserId, value.Id })
                .OnDelete(DeleteBehavior.Cascade);
            item.HasOne<AppUser>().WithMany().HasForeignKey(value => value.UserId).OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static string? SerializePhases(IReadOnlyList<CardioPhaseValues>? phases) =>
        phases == null ? null : JsonSerializer.Serialize(phases, PhaseJsonOptions);

    private static CardioPhaseValues[]? DeserializePhases(string? json) =>
        json == null ? null : JsonSerializer.Deserialize<CardioPhaseValues[]>(json, PhaseJsonOptions);

    private static bool PhasesEqual(IReadOnlyList<CardioPhaseValues>? left, IReadOnlyList<CardioPhaseValues>? right) =>
        left == null ? right == null : right != null && left.SequenceEqual(right);

    private static int PhasesHash(IReadOnlyList<CardioPhaseValues>? phases) =>
        phases == null ? 0 : phases.Aggregate(0, (hash, phase) => HashCode.Combine(hash, phase));

    private static CardioPhaseValues[]? PhasesSnapshot(IReadOnlyList<CardioPhaseValues>? phases) =>
        phases?.ToArray();

    private static string? SerializePauses(IReadOnlyList<CardioPauseValues>? pauses) =>
        pauses == null ? null : JsonSerializer.Serialize(pauses, PhaseJsonOptions);

    private static CardioPauseValues[]? DeserializePauses(string? json) =>
        json == null ? null : JsonSerializer.Deserialize<CardioPauseValues[]>(json, PhaseJsonOptions);

    private static bool PausesEqual(IReadOnlyList<CardioPauseValues>? left, IReadOnlyList<CardioPauseValues>? right) =>
        left == null ? right == null : right != null && left.SequenceEqual(right);

    private static int PausesHash(IReadOnlyList<CardioPauseValues>? pauses) =>
        pauses == null ? 0 : pauses.Aggregate(0, (hash, pause) => HashCode.Combine(hash, pause));

    private static CardioPauseValues[]? PausesSnapshot(IReadOnlyList<CardioPauseValues>? pauses) =>
        pauses?.ToArray();

    /// <summary>Maps the target of a cardio block to a jsonb column; the record compares by value.</summary>
    private static void MapCardioBlockTarget(PropertyBuilder<CardioBlockTarget?> property) =>
        property
            .HasColumnType(JsonbColumnType)
            .HasConversion(
                target => JsonSerializer.Serialize(target, PhaseJsonOptions),
                json => JsonSerializer.Deserialize<CardioBlockTarget>(json, PhaseJsonOptions));

    /// <summary>Maps a list of records to a jsonb column compared by its items.</summary>
    private static void MapJsonbList<T>(PropertyBuilder<IReadOnlyList<T>?> property) =>
        property
            .HasColumnType(JsonbColumnType)
            .HasConversion(
                items => SerializeList(items),
                json => DeserializeList<T>(json),
                new ValueComparer<IReadOnlyList<T>?>(
                    (left, right) => ListsEqual(left, right),
                    items => ListHash(items),
                    items => ListSnapshot(items)));

    private static string? SerializeList<T>(IReadOnlyList<T>? items) =>
        items == null ? null : JsonSerializer.Serialize(items, PhaseJsonOptions);

    private static T[]? DeserializeList<T>(string? json) =>
        json == null ? null : JsonSerializer.Deserialize<T[]>(json, PhaseJsonOptions);

    private static bool ListsEqual<T>(IReadOnlyList<T>? left, IReadOnlyList<T>? right) =>
        left == null ? right == null : right != null && left.SequenceEqual(right);

    private static int ListHash<T>(IReadOnlyList<T>? items) =>
        items == null ? 0 : items.Aggregate(0, (hash, item) => HashCode.Combine(hash, item));

    private static T[]? ListSnapshot<T>(IReadOnlyList<T>? items) => items?.ToArray();

    private static void ConfigureTraining(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<Exercise>(exercise =>
        {
            exercise.ToTable("exercises", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_exercises_name", NameNotBlankCheck);
                table.HasCheckConstraint(
                    "CK_exercises_catalog_ownership",
                    "(\"OwnerUserId\" IS NULL AND \"CatalogVersion\" IS NOT NULL AND \"IsArchived\" = FALSE) OR " +
                    "(\"OwnerUserId\" IS NOT NULL AND \"CatalogVersion\" IS NULL)");
                table.HasCheckConstraint(
                    "CK_exercises_type",
                    "\"ExerciseType\" IN ('strength', 'bodyweightLoaded', 'bodyweightOnly', 'assisted', " +
                    "'duration', 'durationLoaded', 'carry')");
                table.HasCheckConstraint(
                    "CK_exercises_bodyweight_factor",
                    "\"BodyweightFactor\" IS NULL OR (\"BodyweightFactor\" >= 0 AND \"BodyweightFactor\" <= 1)");
                table.HasCheckConstraint(
                    "CK_exercises_weight_factor",
                    "\"WeightFactor\" IS NULL OR (\"WeightFactor\" > 0 AND \"WeightFactor\" <= 10)");
            });
            exercise.HasKey(item => item.Id);
            exercise.Property(item => item.Name).HasMaxLength(160).IsRequired();
            exercise.Property(item => item.EnglishName).HasMaxLength(160);
            exercise.Property(item => item.Description).HasMaxLength(2_000);
            exercise.Property(item => item.TargetMuscle).HasMaxLength(100);
            exercise.Property(item => item.MuscleGroup).HasMaxLength(100);
            exercise.Property(item => item.PrimaryMuscles).HasDefaultValueSql("'{}'::text[]");
            exercise.Property(item => item.SecondaryMuscles).HasDefaultValueSql("'{}'::text[]");
            exercise.Property(item => item.Equipment).HasMaxLength(100);
            exercise.Property(item => item.ExerciseType)
                .HasConversion(new ValueConverter<ExerciseType, string>(
                    value => ExerciseTypes.ToStorageValue(value),
                    value => ExerciseTypes.Parse(value)))
                .HasMaxLength(32)
                .IsRequired();
            exercise.Property(item => item.Notes).HasMaxLength(2_000);
            exercise.Property(item => item.BodyweightFactor).HasPrecision(5, 4);
            exercise.Property(item => item.WeightFactor).HasPrecision(5, 3);
            exercise.Property(item => item.CatalogVersion).HasMaxLength(32);
            exercise.Property(item => item.Version).IsConcurrencyToken();
            exercise.HasIndex(item => new { item.OwnerUserId, item.Name });
            exercise.HasIndex(item => new { item.OwnerUserId, item.TargetMuscle });
            exercise.HasIndex(item => new { item.OwnerUserId, item.MuscleGroup });
            exercise.HasIndex(item => new { item.OwnerUserId, item.Equipment });
            exercise.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.OwnerUserId)
                .OnDelete(DeleteBehavior.Cascade);

            DateTime catalogCreatedAt = new(2026, 8, 18, 0, 0, 0, DateTimeKind.Utc);
            DateTime catalogUpdatedAt = new(2026, 10, 17, 0, 0, 0, DateTimeKind.Utc);
            exercise.HasData(ExerciseCatalogSnapshot.Document.Entries.Select(item => new Exercise
            {
                Id = item.Id,
                Name = item.Name,
                EnglishName = item.EnglishName,
                Description = item.Description,
                TargetMuscle = item.TargetMuscle,
                MuscleGroup = item.MuscleGroup,
                PrimaryMuscles = [.. item.PrimaryMuscles],
                SecondaryMuscles = [.. item.SecondaryMuscles],
                Equipment = item.Equipment,
                ExerciseType = ExerciseTypes.Parse(item.ExerciseType),
                BodyweightFactor = item.BodyweightFactor,
                WeightFactor = item.WeightFactor,
                CatalogVersion = ExerciseCatalogSnapshot.Document.CatalogVersion,
                CreatedAtUtc = catalogCreatedAt,
                UpdatedAtUtc = catalogUpdatedAt,
                Version = 1,
            }));
        });

        modelBuilder.Entity<MobilityExercise>(mobility =>
        {
            mobility.ToTable("mobility_exercises", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_mobility_exercises_name", NameNotBlankCheck);
                table.HasCheckConstraint(
                    "CK_mobility_exercises_kind",
                    "\"Kind\" IN ('stretch', 'mobility', 'foamRoll')");
                table.HasCheckConstraint(
                    "CK_mobility_exercises_duration",
                    "\"DefaultDurationSeconds\" > 0 AND \"DefaultDurationSeconds\" <= 3600");
            });
            mobility.HasKey(item => item.Id);
            mobility.Property(item => item.Id).ValueGeneratedNever();
            mobility.Property(item => item.Name).HasMaxLength(160).IsRequired();
            mobility.Property(item => item.EnglishName).HasMaxLength(160);
            mobility.Property(item => item.Instructions).HasMaxLength(2_000).IsRequired();
            mobility.Property(item => item.Kind)
                .HasConversion(new ValueConverter<MobilityExerciseKind, string>(
                    value => MobilityExerciseKinds.ToStorageValue(value),
                    value => MobilityExerciseKinds.Parse(value)))
                .HasMaxLength(16)
                .IsRequired();
            mobility.Property(item => item.Regions).IsRequired();
            mobility.Property(item => item.Equipment).HasMaxLength(100).IsRequired();
            mobility.Property(item => item.CatalogVersion).HasMaxLength(32).IsRequired();
            mobility.HasIndex(item => item.Name).IsUnique();
            mobility.HasIndex(item => item.Kind);
            mobility.HasData(MobilityCatalogSnapshot.Rows());
        });

        modelBuilder.Entity<TrainingPlan>(plan =>
        {
            plan.ToTable("training_plans", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_training_plans_name", NameNotBlankCheck);
                table.HasCheckConstraint("CK_training_plans_sort_order", PositionNonNegativeCheck.Replace("Position", "SortOrder"));
                table.HasCheckConstraint(
                    "CK_training_plans_previous_value_source",
                    "\"PreviousValueSource\" IN ('exercise', 'plan', 'workout')");
            });
            plan.HasKey(item => item.Id);
            plan.HasAlternateKey(item => new { item.UserId, item.Id });
            plan.Property(item => item.UserId).ValueGeneratedNever();
            plan.Property(item => item.Name).HasMaxLength(160).IsRequired();
            plan.Property(item => item.Notes).HasMaxLength(2_000);
            plan.Property(item => item.PreviousValueSource)
                .HasConversion(new ValueConverter<PreviousValueSource, string>(
                    value => PreviousValueSources.ToStorageValue(value),
                    value => PreviousValueSources.Parse(value)))
                .HasMaxLength(16)
                .IsRequired();
            plan.Property(item => item.Version).IsConcurrencyToken();
            plan.HasIndex(item => new { item.UserId, item.SortOrder });
            plan.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<TrainingPlanEntry>(entry =>
        {
            entry.ToTable("training_plan_entries", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_training_plan_entries_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_training_plan_entries_warmup_sets", "\"WarmupSets\" BETWEEN 0 AND 20");
                table.HasCheckConstraint("CK_training_plan_entries_working_sets", "\"WorkingSets\" BETWEEN 0 AND 50");
                table.HasCheckConstraint(
                    "CK_training_plan_entries_sets",
                    "\"WarmupSets\" + \"WorkingSets\" BETWEEN 1 AND 50");
                table.HasCheckConstraint(
                    "CK_training_plan_entries_target_repetitions",
                    "(\"TargetRepetitionsLow\" IS NULL AND \"TargetRepetitionsHigh\" IS NULL) OR " +
                    "(\"TargetRepetitionsLow\" IS NOT NULL AND \"TargetRepetitionsHigh\" IS NOT NULL AND " +
                    "\"TargetRepetitionsLow\" >= 1 AND \"TargetRepetitionsLow\" <= \"TargetRepetitionsHigh\" AND " +
                    "\"TargetRepetitionsHigh\" <= 100)");
            });
            entry.HasKey(item => item.Id);
            entry.Property(item => item.UserId).ValueGeneratedNever();
            entry.Property(item => item.Notes).HasMaxLength(2_000);
            entry.HasIndex(item => new { item.PlanId, item.Position }).IsUnique();
            entry.HasIndex(item => new { item.UserId, item.PlanId });
            entry.HasOne<TrainingPlan>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.PlanId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            entry.HasOne<Exercise>()
                .WithMany()
                .HasForeignKey(item => item.ExerciseId)
                .OnDelete(DeleteBehavior.Restrict);
            entry.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        ConfigureTrainingSchedule(modelBuilder);
        ConfigureTrainingBreaksAndGoals(modelBuilder);

        modelBuilder.Entity<Workout>(workout =>
        {
            workout.ToTable("workouts", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_workouts_title", NameNotBlankCheck.Replace("Name", "Title"));
                table.HasCheckConstraint(
                    "CK_workouts_end_after_start",
                    "\"EndedAtUtc\" IS NULL OR \"EndedAtUtc\" > \"StartedAtUtc\"");
                table.HasCheckConstraint(
                    "CK_workouts_previous_value_source",
                    "\"PreviousValueSource\" IN ('exercise', 'plan', 'workout')");
                table.HasCheckConstraint(
                    "CK_workouts_sample_interval",
                    "\"SampleIntervalSeconds\" BETWEEN 1 AND 60");
                AddEnergyChecks(table, "workouts");
            });
            workout.HasKey(item => item.Id);
            workout.HasAlternateKey(item => new { item.UserId, item.Id });
            workout.Property(item => item.UserId).ValueGeneratedNever();
            workout.Property(item => item.Title).HasMaxLength(160).IsRequired();
            workout.Property(item => item.Notes).HasMaxLength(2_000);
            workout.Property(item => item.PreviousValueSource)
                .HasConversion(new ValueConverter<PreviousValueSource, string>(
                    value => PreviousValueSources.ToStorageValue(value),
                    value => PreviousValueSources.Parse(value)))
                .HasMaxLength(16)
                .IsRequired();
            workout.Property(item => item.SampleIntervalSeconds).HasDefaultValue(WorkoutHeartRateSeries.DefaultSampleIntervalSeconds);
            workout.Property(item => item.HeartRateBpm).HasColumnType(IntegerArray).HasDefaultValueSql("'{}'::integer[]").IsRequired();
            workout.Property(item => item.HeartRateSensorName).HasMaxLength(WorkoutHeartRateSeries.MaximumSensorNameLength);
            workout.Property(item => item.EnergyKcal).HasPrecision(8, 2);
            workout.Property(item => item.EnergyMethod).HasMaxLength(UnitEnergyMethods.MaximumLength);
            workout.Property(item => item.EnergyAlgorithm).HasMaxLength(UnitEnergy.MaximumAlgorithmLength);
            workout.Property(item => item.Version).IsConcurrencyToken();
            workout.HasIndex(item => item.UserId)
                .IsUnique()
                .HasDatabaseName("UX_workouts_one_active_per_user")
                .HasFilter("\"EndedAtUtc\" IS NULL AND \"DeletedAtUtc\" IS NULL");
            workout.HasIndex(item => new { item.UserId, item.EndedAtUtc }).IsDescending(false, true);
            workout.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
            workout.HasOne<TrainingPlan>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.SourcePlanId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
            workout.HasOne<Workout>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.SourceWorkoutId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
        });

        modelBuilder.Entity<CardioSession>(session =>
        {
            session.ToTable("cardio_sessions", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_cardio_sessions_end_after_start", "\"EndedAtUtc\" > \"StartedAtUtc\"");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_activity_type",
                    $"\"ActivityType\" IN ({string.Join(", ", CardioActivityTypes.Known.Select(type => $"'{type}'"))})");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_target_zone",
                    "(\"TargetZoneLowBpm\" IS NULL AND \"TargetZoneHighBpm\" IS NULL) OR (\"TargetZoneLowBpm\" >= 40 AND \"TargetZoneHighBpm\" <= 230 AND \"TargetZoneLowBpm\" < \"TargetZoneHighBpm\")");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_sample_interval",
                    "\"SampleIntervalSeconds\" BETWEEN 1 AND 60");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_source",
                    $"\"Source\" IS NULL OR \"Source\" IN ({string.Join(", ", CardioSessionSources.Known.Select(source => $"'{source}'"))})");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_recovery",
                    "(\"RecoveryStartBpm\" IS NULL AND \"RecoveryEndBpm\" IS NULL) OR (\"RecoveryStartBpm\" BETWEEN 25 AND 250 AND \"RecoveryEndBpm\" BETWEEN 25 AND 250)");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_elevation",
                    $"(\"ElevationGainM\" IS NULL OR \"ElevationGainM\" BETWEEN 0 AND {CardioSessionTrackValidation.MaximumElevationM}) AND " +
                    $"(\"ElevationLossM\" IS NULL OR \"ElevationLossM\" BETWEEN 0 AND {CardioSessionTrackValidation.MaximumElevationM})");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_average_heart_rate",
                    "\"AverageHeartRateBpm\" IS NULL OR \"AverageHeartRateBpm\" BETWEEN 25 AND 250");
                table.HasCheckConstraint(
                    "CK_cardio_sessions_incline",
                    $"\"InclinePercent\" IS NULL OR (\"ActivityType\" = '{CardioActivityTypes.Treadmill}' AND " +
                    "\"InclinePercent\" >= 0 AND \"InclinePercent\" <= 30)");
                AddEnergyChecks(table, "cardio_sessions");
            });
            session.HasKey(item => item.Id);
            session.HasAlternateKey(item => new { item.UserId, item.Id });
            session.Property(item => item.UserId).ValueGeneratedNever();
            session.Property(item => item.ActivityType).HasMaxLength(32).IsRequired();
            session.Property(item => item.HeartRateBpm).HasColumnType(IntegerArray).IsRequired();
            session.Property(item => item.RrIntervalsMs).HasColumnType(IntegerArray).IsRequired();
            session.Property(item => item.SensorName).HasMaxLength(100);
            session.Property(item => item.DistanceKm).HasPrecision(8, 3);
            session.Property(item => item.AveragePowerWatts).HasPrecision(7, 2);
            session.Property(item => item.InclinePercent).HasPrecision(3, 1);
            session.HasIndex(item => new { item.UserId, item.CardioBlockId }).HasFilter("\"CardioBlockId\" IS NOT NULL");
            session.HasIndex(item => new { item.UserId, item.CompletedPlanId }).HasFilter("\"CompletedPlanId\" IS NOT NULL");
            session.Property(item => item.EnergyKcal).HasPrecision(8, 2);
            session.Property(item => item.EnergyMethod).HasMaxLength(UnitEnergyMethods.MaximumLength);
            session.Property(item => item.EnergyAlgorithm).HasMaxLength(UnitEnergy.MaximumAlgorithmLength);
            session.Property(item => item.Notes).HasMaxLength(2_000);
            session.Property(item => item.TemplateName).HasMaxLength(100);
            session.Property(item => item.Source).HasMaxLength(CardioSessionSources.MaximumSourceLength);
            session.Property(item => item.SourceName).HasMaxLength(CardioSessionSources.MaximumSourceNameLength);
            session.Property(item => item.Phases)
                .HasColumnType(JsonbColumnType)
                .HasConversion(
                    phases => SerializePhases(phases),
                    json => DeserializePhases(json),
                    new ValueComparer<IReadOnlyList<CardioPhaseValues>?>(
                        (left, right) => PhasesEqual(left, right),
                        phases => PhasesHash(phases),
                        phases => PhasesSnapshot(phases)));
            session.Property(item => item.Pauses)
                .HasColumnType(JsonbColumnType)
                .HasConversion(
                    pauses => SerializePauses(pauses),
                    json => DeserializePauses(json),
                    new ValueComparer<IReadOnlyList<CardioPauseValues>?>(
                        (left, right) => PausesEqual(left, right),
                        pauses => PausesHash(pauses),
                        pauses => PausesSnapshot(pauses)));
            MapJsonbList(session.Property(item => item.Splits));
            MapJsonbList(session.Property(item => item.BestEfforts));
            session.Property(item => item.Version).IsConcurrencyToken();
            session.HasIndex(item => new { item.UserId, item.StartedAtUtc })
                .IsDescending(false, true);
            session.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<CardioTrack>(track =>
        {
            track.ToTable("cardio_tracks", DatabaseSchemas.Training, table =>
                table.HasCheckConstraint(
                    "CK_cardio_tracks_points",
                    $"cardinality(\"OffsetsMs\") BETWEEN 1 AND {CardioTrackValidation.MaximumPoints} AND " +
                    "cardinality(\"LatitudesE6\") = cardinality(\"OffsetsMs\") AND " +
                    "cardinality(\"LongitudesE6\") = cardinality(\"OffsetsMs\") AND " +
                    "(\"AltitudesDm\" IS NULL OR cardinality(\"AltitudesDm\") = cardinality(\"OffsetsMs\"))"));
            track.HasKey(item => item.SessionId);
            track.Property(item => item.SessionId).ValueGeneratedNever();
            track.Property(item => item.UserId).ValueGeneratedNever();
            track.Property(item => item.OffsetsMs).HasColumnType(IntegerArray).IsRequired();
            track.Property(item => item.LatitudesE6).HasColumnType(IntegerArray).IsRequired();
            track.Property(item => item.LongitudesE6).HasColumnType(IntegerArray).IsRequired();
            track.Property(item => item.AltitudesDm).HasColumnType(IntegerArray);
            // The track goes with its session, which must belong to the same user.
            track.HasOne<CardioSession>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.SessionId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            track.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<WorkoutExercise>(exercise =>
        {
            exercise.ToTable("workout_exercises", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_workout_exercises_name", "length(trim(\"ExerciseNameSnapshot\")) > 0");
                table.HasCheckConstraint("CK_workout_exercises_position", PositionNonNegativeCheck);
            });
            exercise.HasKey(item => item.Id);
            exercise.HasAlternateKey(item => new { item.UserId, item.Id });
            exercise.Property(item => item.UserId).ValueGeneratedNever();
            exercise.Property(item => item.ExerciseNameSnapshot).HasMaxLength(160).IsRequired();
            exercise.Property(item => item.ExerciseTypeSnapshot)
                .HasConversion(new ValueConverter<ExerciseType, string>(
                    value => ExerciseTypes.ToStorageValue(value),
                    value => ExerciseTypes.Parse(value)))
                .HasMaxLength(32)
                .IsRequired();
            exercise.Property(item => item.Notes).HasMaxLength(2_000);
            exercise.HasIndex(item => new { item.WorkoutId, item.Position }).IsUnique();
            exercise.HasIndex(item => new { item.UserId, item.SourceExerciseId });
            exercise.HasOne<Workout>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.WorkoutId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            exercise.HasOne<Exercise>()
                .WithMany()
                .HasForeignKey(item => item.SourceExerciseId)
                .OnDelete(DeleteBehavior.Restrict);
            exercise.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<WorkoutSet>(set =>
        {
            set.ToTable("workout_sets", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_workout_sets_position", PositionNonNegativeCheck);
                table.HasCheckConstraint(
                    "CK_workout_sets_type",
                    "\"SetType\" IN ('normal', 'warmup', 'dropset')");
                table.HasCheckConstraint(
                    "CK_workout_sets_weight",
                    "\"WeightKg\" IS NULL OR (\"WeightKg\" >= 0 AND \"WeightKg\" <= 10000)");
                table.HasCheckConstraint(
                    "CK_workout_sets_repetitions",
                    "\"Repetitions\" IS NULL OR (\"Repetitions\" >= 0 AND \"Repetitions\" <= 10000)");
                table.HasCheckConstraint(
                    "CK_workout_sets_duration",
                    "\"DurationSeconds\" IS NULL OR (\"DurationSeconds\" >= 1 AND \"DurationSeconds\" <= 7200)");
                table.HasCheckConstraint(
                    "CK_workout_sets_distance",
                    "\"DistanceMeters\" IS NULL OR (\"DistanceMeters\" >= 1 AND \"DistanceMeters\" <= 10000)");
                table.HasCheckConstraint("CK_workout_sets_rir", "\"Rir\" IS NULL OR (\"Rir\" >= 0 AND \"Rir\" <= 10)");
            });
            set.HasKey(item => item.Id);
            set.Property(item => item.UserId).ValueGeneratedNever();
            set.Property(item => item.SetType)
                .HasConversion(new ValueConverter<WorkoutSetType, string>(
                    value => WorkoutSetTypes.ToStorageValue(value),
                    value => WorkoutSetTypes.ParseOrNormal(value)))
                .HasMaxLength(16)
                .IsRequired();
            set.Property(item => item.WeightKg).HasPrecision(7, 2);
            set.Property(item => item.Rir).HasPrecision(4, 2);
            set.Property(item => item.Notes).HasMaxLength(2_000);
            set.HasIndex(item => new { item.WorkoutExerciseId, item.Position }).IsUnique();
            set.HasIndex(item => new { item.UserId, item.WorkoutId });
            set.HasOne<Workout>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.WorkoutId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            set.HasOne<WorkoutExercise>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.WorkoutExerciseId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            set.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        ConfigureWorkoutMobilityEntries(modelBuilder);
        ConfigureCardioBlocks(modelBuilder);
    }

    /// <summary>Cardio blocks of plans and workouts: same bounds, cascading with their parent.</summary>
    private static void ConfigureCardioBlocks(ModelBuilder modelBuilder)
    {
        const string placementCheck = "\"Placement\" IN ('before', 'after')";
        const string kindCheck = "\"Kind\" IN ('warmup', 'cooldown', 'standalone')";
        const string minutesCheck = "\"TargetMinutes\" BETWEEN 1 AND 180";
        modelBuilder.Entity<TrainingPlanCardioBlock>(block =>
        {
            block.ToTable("training_plan_cardio_blocks", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_training_plan_cardio_blocks_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_training_plan_cardio_blocks_placement", placementCheck);
                table.HasCheckConstraint("CK_training_plan_cardio_blocks_kind", kindCheck);
                table.HasCheckConstraint("CK_training_plan_cardio_blocks_minutes", minutesCheck);
            });
            block.HasKey(item => item.Id);
            block.Property(item => item.Id).ValueGeneratedNever();
            block.Property(item => item.UserId).ValueGeneratedNever();
            block.Property(item => item.Placement).HasMaxLength(16).IsRequired();
            block.Property(item => item.Kind).HasMaxLength(16).IsRequired();
            block.Property(item => item.ActivityType).HasMaxLength(32).IsRequired();
            block.Property(item => item.Intensity).HasMaxLength(CardioBlockValidation.MaximumIntensityLength);
            MapCardioBlockTarget(block.Property(item => item.Target));
            block.HasIndex(item => new { item.PlanId, item.Position }).IsUnique();
            block.HasIndex(item => new { item.UserId, item.PlanId });
            block.HasOne<TrainingPlan>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.PlanId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            block.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
        modelBuilder.Entity<WorkoutCardioBlock>(block =>
        {
            block.ToTable("workout_cardio_blocks", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_workout_cardio_blocks_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_workout_cardio_blocks_placement", placementCheck);
                table.HasCheckConstraint("CK_workout_cardio_blocks_kind", kindCheck);
                table.HasCheckConstraint("CK_workout_cardio_blocks_minutes", minutesCheck);
            });
            block.HasKey(item => item.Id);
            block.Property(item => item.Id).ValueGeneratedNever();
            block.Property(item => item.UserId).ValueGeneratedNever();
            block.Property(item => item.Placement).HasMaxLength(16).IsRequired();
            block.Property(item => item.Kind).HasMaxLength(16).IsRequired();
            block.Property(item => item.ActivityType).HasMaxLength(32).IsRequired();
            block.Property(item => item.Intensity).HasMaxLength(CardioBlockValidation.MaximumIntensityLength);
            MapCardioBlockTarget(block.Property(item => item.Target));
            block.HasIndex(item => new { item.WorkoutId, item.Position }).IsUnique();
            block.HasIndex(item => new { item.UserId, item.WorkoutId });
            block.HasOne<Workout>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.WorkoutId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            block.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureWorkoutMobilityEntries(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<WorkoutMobilityEntry>(entry =>
        {
            entry.ToTable("workout_mobility_entries", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_workout_mobility_entries_position", PositionNonNegativeCheck);
                table.HasCheckConstraint(
                    "CK_workout_mobility_entries_duration",
                    "\"DurationSeconds\" >= 5 AND \"DurationSeconds\" <= 1800");
            });
            entry.HasKey(item => item.Id);
            entry.Property(item => item.Id).ValueGeneratedNever();
            entry.Property(item => item.UserId).ValueGeneratedNever();
            entry.HasIndex(item => new { item.WorkoutId, item.Position }).IsUnique();
            entry.HasIndex(item => new { item.UserId, item.WorkoutId });
            entry.HasIndex(item => item.MobilityExerciseId);
            entry.HasOne<Workout>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.WorkoutId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Cascade);
            entry.HasOne<MobilityExercise>()
                .WithMany()
                .HasForeignKey(item => item.MobilityExerciseId)
                .OnDelete(DeleteBehavior.Restrict);
            entry.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureBodyTracking(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<BodyGoal>(goal =>
        {
            goal.ToTable("body_goals", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_body_goals_start_weight", "\"StartWeightKg\" > 0");
                table.HasCheckConstraint("CK_body_goals_target_weight", "\"TargetWeightKg\" > 0");
                table.HasCheckConstraint(
                    "CK_body_goals_target_date",
                    "\"TargetDate\" IS NULL OR \"TargetDate\" >= \"StartDate\"");
                table.HasCheckConstraint(
                    "CK_body_goals_kind",
                    "\"Kind\" IN ('Bulk', 'Maintain', 'Cut')");
            });
            goal.HasKey(item => item.Id);
            goal.Property(item => item.Kind).HasConversion<string>().HasMaxLength(16);
            goal.Property(item => item.StartWeightKg).HasPrecision(6, 2);
            goal.Property(item => item.TargetWeightKg).HasPrecision(6, 2);
            goal.Property(item => item.Version).IsConcurrencyToken();
            goal.HasIndex(item => item.UserId)
                .IsUnique()
                .HasFilter("\"EndedAtUtc\" IS NULL");
            goal.HasIndex(item => new { item.UserId, item.StartDate });
            goal.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<DailyCheckIn>(checkIn =>
        {
            checkIn.ToTable("daily_check_ins", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_daily_check_ins_weight", "\"WeightKg\" > 0");
                table.HasCheckConstraint("CK_daily_check_ins_calories", "\"CaloriesKcal\" IS NULL OR \"CaloriesKcal\" >= 0");
                table.HasCheckConstraint("CK_daily_check_ins_protein", "\"ProteinGrams\" IS NULL OR \"ProteinGrams\" >= 0");
                table.HasCheckConstraint("CK_daily_check_ins_carbohydrate", "\"CarbohydrateGrams\" IS NULL OR \"CarbohydrateGrams\" >= 0");
                table.HasCheckConstraint("CK_daily_check_ins_fat", "\"FatGrams\" IS NULL OR \"FatGrams\" >= 0");
                table.HasCheckConstraint("CK_daily_check_ins_steps", "\"Steps\" IS NULL OR \"Steps\" >= 0");
                table.HasCheckConstraint("CK_daily_check_ins_resting_hr", "\"RestingHeartRateBpm\" IS NULL OR (\"RestingHeartRateBpm\" >= 25 AND \"RestingHeartRateBpm\" <= 150)");
                table.HasCheckConstraint("CK_daily_check_ins_resting_hrv", "\"RestingHrvMs\" IS NULL OR (\"RestingHrvMs\" >= 1 AND \"RestingHrvMs\" <= 300)");
                table.HasCheckConstraint("CK_daily_check_ins_body_fat", "\"BodyFatPercent\" IS NULL OR (\"BodyFatPercent\" >= 2 AND \"BodyFatPercent\" <= 70)");
                table.HasCheckConstraint("CK_daily_check_ins_lean_body_mass", "\"LeanBodyMassKg\" IS NULL OR \"LeanBodyMassKg\" > 0");
                table.HasCheckConstraint("CK_daily_check_ins_sleep", "\"SleepMinutes\" IS NULL OR (\"SleepMinutes\" >= 0 AND \"SleepMinutes\" <= 1440)");
            });
            checkIn.HasKey(item => item.Id);
            checkIn.Property(item => item.WeightKg).HasPrecision(6, 2);
            checkIn.Property(item => item.BodyFatPercent).HasPrecision(5, 2);
            checkIn.Property(item => item.LeanBodyMassKg).HasPrecision(6, 2);
            checkIn.Property(item => item.CaloriesKcal).HasPrecision(8, 2);
            checkIn.Property(item => item.ProteinGrams).HasPrecision(7, 2);
            checkIn.Property(item => item.CarbohydrateGrams).HasPrecision(7, 2);
            checkIn.Property(item => item.FatGrams).HasPrecision(7, 2);
            checkIn.Property(item => item.Version).IsConcurrencyToken();
            checkIn.HasIndex(item => new { item.UserId, item.LocalDate }).IsUnique();
            checkIn.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureNutrition(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<NutritionDay>(day =>
        {
            day.ToTable("nutrition_days", DatabaseSchemas.Tracking, table =>
                table.HasCheckConstraint("CK_nutrition_days_day_kind", "\"DayKind\" IS NULL OR \"DayKind\" IN ('Training', 'Rest')"));
            day.HasKey(item => item.Id);
            day.Property(item => item.DayKind).HasConversion<string>().HasMaxLength(16);
            day.HasAlternateKey(item => new { item.UserId, item.Id });
            day.Property(item => item.Version).IsConcurrencyToken();
            day.HasIndex(item => new { item.UserId, item.LocalDate }).IsUnique();
            day.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<NutritionEntry>(entry =>
        {
            entry.ToTable("nutrition_entries", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_nutrition_entries_meal", "\"Meal\" IN ('Breakfast', 'Lunch', 'Dinner', 'Snacks')");
                table.HasCheckConstraint("CK_nutrition_entries_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_nutrition_entries_name", "length(trim(\"ProductName\")) > 0");
                table.HasCheckConstraint("CK_nutrition_entries_amount", "\"AmountGrams\" > 0");
                table.HasCheckConstraint("CK_nutrition_entries_kcal", "\"Kilocalories\" >= 0");
                table.HasCheckConstraint("CK_nutrition_entries_macros", "(\"ProteinGrams\" IS NULL OR \"ProteinGrams\" >= 0) AND (\"CarbohydrateGrams\" IS NULL OR \"CarbohydrateGrams\" >= 0) AND (\"FatGrams\" IS NULL OR \"FatGrams\" >= 0)");
                table.HasCheckConstraint("CK_nutrition_entries_basis", "\"BasisGrams\" > 0 AND \"KilocaloriesPerBasis\" >= 0");
                table.HasCheckConstraint("CK_nutrition_entries_basis_macros", "(\"ProteinGramsPerBasis\" IS NULL OR \"ProteinGramsPerBasis\" >= 0) AND (\"CarbohydrateGramsPerBasis\" IS NULL OR \"CarbohydrateGramsPerBasis\" >= 0) AND (\"FatGramsPerBasis\" IS NULL OR \"FatGramsPerBasis\" >= 0)");
                table.HasCheckConstraint("CK_nutrition_entries_salt", "(\"SaltGrams\" IS NULL OR \"SaltGrams\" >= 0) AND (\"SaltGramsPerBasis\" IS NULL OR \"SaltGramsPerBasis\" >= 0)");
                table.HasCheckConstraint("CK_nutrition_entries_fiber", "(\"FiberGrams\" IS NULL OR \"FiberGrams\" >= 0) AND (\"FiberGramsPerBasis\" IS NULL OR \"FiberGramsPerBasis\" >= 0)");
                table.HasCheckConstraint("CK_nutrition_entries_caffeine", "(\"CaffeineMilligrams\" IS NULL OR \"CaffeineMilligrams\" >= 0) AND (\"CaffeineMilligramsPerBasis\" IS NULL OR \"CaffeineMilligramsPerBasis\" >= 0)");
                table.HasCheckConstraint("CK_nutrition_entries_local_time", "extract(second from \"LocalTime\") = 0");
                table.HasCheckConstraint("CK_nutrition_entries_pieces", "(\"PieceGrams\" IS NULL OR \"PieceGrams\" > 0) AND (\"PieceCount\" IS NULL OR (\"PieceCount\" > 0 AND \"PieceGrams\" IS NOT NULL))");
            });
            ConfigureEntryValues(entry);
            entry.Property(item => item.AmountUnit).HasMaxLength(16).IsRequired();
            entry.HasIndex(item => new { item.UserId, item.NutritionDayId, item.Meal, item.Position }).IsUnique();
            entry.HasIndex(item => new { item.UserId, item.Barcode });
            entry.HasOne(item => item.NutritionDay)
                .WithMany(day => day.Entries)
                .HasForeignKey(item => new { item.UserId, item.NutritionDayId })
                .HasPrincipalKey(day => new { day.UserId, day.Id })
                .OnDelete(DeleteBehavior.Cascade);
            entry.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<ReusableMeal>(meal =>
        {
            meal.ToTable("reusable_meals", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_reusable_meals_name", NameNotBlankCheck);
                table.HasCheckConstraint("CK_reusable_meals_portion", "\"StandardPortion\" >= 0.01 AND \"StandardPortion\" <= 100");
                table.HasCheckConstraint("CK_reusable_meals_status", "\"Status\" IN ('Active', 'Archived')");
            });
            meal.HasKey(item => item.Id);
            meal.HasAlternateKey(item => new { item.UserId, item.Id });
            meal.Property(item => item.Name).HasMaxLength(NutritionLimits.MaxReusableMealNameLength).IsRequired();
            meal.Property(item => item.Description).HasMaxLength(NutritionLimits.MaxReusableMealDescriptionLength);
            meal.Property(item => item.PreparationNotes).HasMaxLength(NutritionLimits.MaxReusableMealPreparationNotesLength);
            meal.Property(item => item.StandardPortion).HasPrecision(8, 2);
            meal.Property(item => item.Status).HasConversion<string>().HasMaxLength(16);
            meal.Property(item => item.Version).IsConcurrencyToken();
            meal.HasIndex(item => new { item.UserId, item.Status, item.Name });
            meal.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<ReusableMealComponent>(component =>
        {
            component.ToTable("reusable_meal_components", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_reusable_meal_components_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_reusable_meal_components_name", NameNotBlankCheck);
                table.HasCheckConstraint("CK_reusable_meal_components_amount", "\"AmountGrams\" >= 0.01 AND \"AmountGrams\" <= 100000");
                table.HasCheckConstraint("CK_reusable_meal_components_kcal", "\"Kilocalories\" >= 0 AND \"KilocaloriesPer100Grams\" >= 0");
                table.HasCheckConstraint("CK_reusable_meal_components_basis", "\"BasisGrams\" > 0");
                table.HasCheckConstraint("CK_reusable_meal_components_macros", "(\"ProteinGrams\" IS NULL OR \"ProteinGrams\" >= 0) AND (\"CarbohydrateGrams\" IS NULL OR \"CarbohydrateGrams\" >= 0) AND (\"FatGrams\" IS NULL OR \"FatGrams\" >= 0)");
                table.HasCheckConstraint("CK_reusable_meal_components_per100_macros", "(\"ProteinGramsPer100Grams\" IS NULL OR \"ProteinGramsPer100Grams\" >= 0) AND (\"CarbohydrateGramsPer100Grams\" IS NULL OR \"CarbohydrateGramsPer100Grams\" >= 0) AND (\"FatGramsPer100Grams\" IS NULL OR \"FatGramsPer100Grams\" >= 0)");
                table.HasCheckConstraint("CK_reusable_meal_components_salt", "(\"SaltGrams\" IS NULL OR \"SaltGrams\" >= 0) AND (\"SaltGramsPer100Grams\" IS NULL OR (\"SaltGramsPer100Grams\" >= 0 AND \"SaltGramsPer100Grams\" <= 100))");
                table.HasCheckConstraint("CK_reusable_meal_components_fiber", "(\"FiberGrams\" IS NULL OR \"FiberGrams\" >= 0) AND (\"FiberGramsPer100Grams\" IS NULL OR (\"FiberGramsPer100Grams\" >= 0 AND \"FiberGramsPer100Grams\" <= 100))");
                table.HasCheckConstraint("CK_reusable_meal_components_caffeine", "(\"CaffeineMilligrams\" IS NULL OR \"CaffeineMilligrams\" >= 0) AND (\"CaffeineMilligramsPer100Grams\" IS NULL OR (\"CaffeineMilligramsPer100Grams\" >= 0 AND \"CaffeineMilligramsPer100Grams\" <= 100000))");
                table.HasCheckConstraint("CK_reusable_meal_components_pieces", "(\"PieceGrams\" IS NULL OR \"PieceGrams\" > 0) AND (\"PieceCount\" IS NULL OR (\"PieceCount\" > 0 AND \"PieceGrams\" IS NOT NULL))");
            });
            component.HasKey(item => item.Id);
            component.Property(item => item.Name).HasMaxLength(NutritionLimits.MaxComponentNameLength).IsRequired();
            component.Property(item => item.Brand).HasMaxLength(160);
            component.Property(item => item.Provider).HasMaxLength(NutritionLimits.MaxSourceProviderLength);
            component.Property(item => item.Barcode).HasMaxLength(64);
            component.Property(item => item.AmountGrams).HasPrecision(10, 2);
            component.Property(item => item.Kilocalories).HasPrecision(10, 2);
            component.Property(item => item.ProteinGrams).HasPrecision(10, 2);
            component.Property(item => item.CarbohydrateGrams).HasPrecision(10, 2);
            component.Property(item => item.FatGrams).HasPrecision(10, 2);
            component.Property(item => item.KilocaloriesPer100Grams).HasPrecision(10, 2);
            component.Property(item => item.ProteinGramsPer100Grams).HasPrecision(10, 2);
            component.Property(item => item.CarbohydrateGramsPer100Grams).HasPrecision(10, 2);
            component.Property(item => item.FatGramsPer100Grams).HasPrecision(10, 2);
            component.Property(item => item.SaltGrams).HasPrecision(10, 2);
            component.Property(item => item.SaltGramsPer100Grams).HasPrecision(10, 2);
            component.Property(item => item.FiberGrams).HasPrecision(10, 2);
            component.Property(item => item.FiberGramsPer100Grams).HasPrecision(10, 2);
            component.Property(item => item.CaffeineMilligrams).HasPrecision(12, 2);
            component.Property(item => item.CaffeineMilligramsPer100Grams).HasPrecision(12, 2);
            component.Property(item => item.PieceGrams).HasPrecision(9, 2);
            component.Property(item => item.PieceCount).HasPrecision(7, 2);
            component.Property(item => item.BasisGrams).HasPrecision(10, 2);
            component.HasIndex(item => new { item.UserId, item.ReusableMealId, item.Position }).IsUnique();
            component.HasOne(item => item.ReusableMeal)
                .WithMany(meal => meal.Components)
                .HasForeignKey(item => new { item.UserId, item.ReusableMealId })
                .HasPrincipalKey(meal => new { meal.UserId, meal.Id })
                .OnDelete(DeleteBehavior.Cascade);
            component.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<NutritionDayTemplate>(template =>
        {
            template.ToTable("nutrition_day_templates", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_nutrition_day_templates_name", NameNotBlankCheck);
                table.HasCheckConstraint("CK_nutrition_day_templates_day_kind", "\"DayKind\" IS NULL OR \"DayKind\" IN ('Training', 'Rest')");
            });
            template.HasKey(item => item.Id);
            template.HasAlternateKey(item => new { item.UserId, item.Id });
            template.Property(item => item.Name).HasMaxLength(NutritionLimits.MaxDayTemplateNameLength).IsRequired();
            template.Property(item => item.DayKind).HasConversion<string>().HasMaxLength(16);
            template.Property(item => item.Version).IsConcurrencyToken();
            template.HasIndex(item => new { item.UserId, item.UpdatedAtUtc });
            template.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<NutritionDayTemplateEntry>(entry =>
        {
            entry.ToTable("nutrition_day_template_entries", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_nutrition_day_template_entries_meal", "\"Meal\" IN ('Breakfast', 'Lunch', 'Dinner', 'Snacks')");
                table.HasCheckConstraint("CK_nutrition_day_template_entries_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_nutrition_day_template_entries_name", "length(trim(\"ProductName\")) > 0");
                table.HasCheckConstraint("CK_nutrition_day_template_entries_amount", "\"AmountGrams\" > 0");
                table.HasCheckConstraint("CK_nutrition_day_template_entries_basis", "\"BasisGrams\" > 0 AND \"KilocaloriesPerBasis\" >= 0");
                table.HasCheckConstraint("CK_nutrition_day_template_entries_caffeine", "(\"CaffeineMilligrams\" IS NULL OR \"CaffeineMilligrams\" >= 0) AND (\"CaffeineMilligramsPerBasis\" IS NULL OR \"CaffeineMilligramsPerBasis\" >= 0)");
            });
            ConfigureEntryValues(entry);
            entry.HasIndex(item => new { item.UserId, item.NutritionDayTemplateId, item.Meal, item.Position }).IsUnique();
            entry.HasOne(item => item.NutritionDayTemplate)
                .WithMany(template => template.Entries)
                .HasForeignKey(item => new { item.UserId, item.NutritionDayTemplateId })
                .HasPrincipalKey(template => new { template.UserId, template.Id })
                .OnDelete(DeleteBehavior.Cascade);
            entry.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<WaterIntakeDay>(day =>
        {
            day.ToTable("water_intake_days", DatabaseSchemas.Tracking, table =>
                table.HasCheckConstraint(
                    "CK_water_intake_days_amount",
                    $"\"AmountMl\" >= {WaterIntakeLimits.MinDailyMl} AND \"AmountMl\" <= {WaterIntakeLimits.MaxDailyMl}"));
            day.HasKey(item => item.Id);
            day.Property(item => item.Version).IsConcurrencyToken();
            day.HasIndex(item => new { item.UserId, item.LocalDate }).IsUnique();
            day.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<DailyActivityDay>(day =>
        {
            day.ToTable("daily_activity_days", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint(
                    "CK_daily_activity_days_steps",
                    $"\"Steps\" IS NULL OR (\"Steps\" >= 0 AND \"Steps\" <= {DailyActivityLimits.MaxSteps})");
                table.HasCheckConstraint(
                    "CK_daily_activity_days_active_energy",
                    $"\"ActiveEnergyKcal\" IS NULL OR (\"ActiveEnergyKcal\" >= 0 AND \"ActiveEnergyKcal\" <= {DailyActivityLimits.MaxActiveEnergyKcal})");
            });
            day.HasKey(item => item.Id);
            day.Property(item => item.Version).IsConcurrencyToken();
            day.HasIndex(item => new { item.UserId, item.LocalDate }).IsUnique();
            day.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<DailyRecoveryDay>(day =>
        {
            day.ToTable("daily_recovery_days", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint(
                    "CK_daily_recovery_days_sleep",
                    $"\"SleepMinutes\" IS NULL OR (\"SleepMinutes\" >= {DailyRecoveryLimits.MinSleepMinutes} AND \"SleepMinutes\" <= {DailyRecoveryLimits.MaxSleepMinutes})");
                table.HasCheckConstraint(
                    "CK_daily_recovery_days_resting_heart_rate",
                    $"\"RestingHeartRateBpm\" IS NULL OR (\"RestingHeartRateBpm\" >= {DailyRecoveryLimits.MinRestingHeartRateBpm} AND \"RestingHeartRateBpm\" <= {DailyRecoveryLimits.MaxRestingHeartRateBpm})");
                table.HasCheckConstraint(
                    "CK_daily_recovery_days_hrv",
                    $"\"HrvSdnnMs\" IS NULL OR (\"HrvSdnnMs\" >= {DailyRecoveryLimits.MinHrvSdnnMs} AND \"HrvSdnnMs\" <= {DailyRecoveryLimits.MaxHrvSdnnMs})");
            });
            day.HasKey(item => item.Id);
            day.Property(item => item.Version).IsConcurrencyToken();
            day.HasIndex(item => new { item.UserId, item.LocalDate }).IsUnique();
            day.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<BodyMeasurementDay>(day =>
        {
            day.ToTable("body_measurement_days", DatabaseSchemas.Tracking, table =>
            {
                foreach (BodyMeasure measure in Enum.GetValues<BodyMeasure>())
                {
                    (int minimum, int maximum) = BodyMeasurementLimits.Of(measure);
                    table.HasCheckConstraint(
                        $"CK_body_measurement_days_{measure}",
                        $"\"{measure}Cm\" IS NULL OR (\"{measure}Cm\" >= {minimum} AND \"{measure}Cm\" <= {maximum})");
                }
            });
            day.HasKey(item => item.Id);
            foreach (BodyMeasure measure in Enum.GetValues<BodyMeasure>())
            {
                day.Property($"{measure}Cm").HasPrecision(4, 1);
            }
            day.Property(item => item.Version).IsConcurrencyToken();
            day.HasIndex(item => new { item.UserId, item.LocalDate }).IsUnique();
            day.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<NutritionTargetSchedule>(schedule =>
        {
            schedule.ToTable("nutrition_target_schedules", DatabaseSchemas.Tracking);
            schedule.HasKey(item => item.Id);
            schedule.HasAlternateKey(item => new { item.UserId, item.Id });
            schedule.Property(item => item.Version).IsConcurrencyToken();
            schedule.HasIndex(item => item.UserId).IsUnique();
            schedule.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<NutritionTargetVersion>(version =>
        {
            version.ToTable("nutrition_target_versions", DatabaseSchemas.Tracking, table =>
            {
                table.HasCheckConstraint("CK_nutrition_target_versions_kcal", "\"Kilocalories\" > 0 AND \"Kilocalories\" <= 20000");
                table.HasCheckConstraint("CK_nutrition_target_versions_macros", "\"ProteinGrams\" > 0 AND \"ProteinGrams\" <= 2000 AND \"CarbohydrateGrams\" > 0 AND \"CarbohydrateGrams\" <= 2000 AND \"FatGrams\" > 0 AND \"FatGrams\" <= 2000");
                table.HasCheckConstraint("CK_nutrition_target_versions_salt", "\"SaltGrams\" IS NULL OR (\"SaltGrams\" > 0 AND \"SaltGrams\" <= 100)");
                table.HasCheckConstraint("CK_nutrition_target_versions_fiber", "\"FiberGrams\" IS NULL OR (\"FiberGrams\" > 0 AND \"FiberGrams\" <= 100)");
                table.HasCheckConstraint("CK_nutrition_target_versions_origin", "\"Origin\" IN ('Manual', 'Calculated')");
                table.HasCheckConstraint("CK_nutrition_target_versions_manual_metadata", "\"Origin\" <> 'Manual' OR (\"AlgorithmVersion\" IS NULL AND \"Reason\" IS NULL AND \"BodyGoalId\" IS NULL AND \"Derivation\" IS NULL)");
                table.HasCheckConstraint("CK_nutrition_target_versions_calculated_metadata", "\"Origin\" <> 'Calculated' OR (\"AlgorithmVersion\" IS NOT NULL AND \"Reason\" IS NOT NULL AND \"Derivation\" IS NOT NULL AND jsonb_typeof(\"Derivation\") = 'object')");
                table.HasCheckConstraint("CK_nutrition_target_versions_name", NameNotBlankCheck);
                table.HasCheckConstraint("CK_nutrition_target_versions_category", "\"Category\" IN ('Custom', 'Cut', 'Maintenance', 'Bulk')");
                table.HasCheckConstraint("CK_nutrition_target_versions_dates", "\"EffectiveUntil\" IS NULL OR \"EffectiveUntil\" >= \"EffectiveFrom\"");
                table.HasCheckConstraint("CK_nutrition_target_versions_input", "(\"InputMode\" = 'Grams' AND \"ProteinPercent\" IS NULL AND \"CarbohydratePercent\" IS NULL AND \"FatPercent\" IS NULL) OR (\"InputMode\" = 'Percent' AND \"ProteinPercent\" > 0 AND \"CarbohydratePercent\" > 0 AND \"FatPercent\" > 0 AND \"ProteinPercent\" + \"CarbohydratePercent\" + \"FatPercent\" = 100)");
                table.HasCheckConstraint("CK_nutrition_target_versions_rest", "(\"RestKilocalories\" IS NULL AND \"RestInputMode\" IS NULL AND \"RestProteinGrams\" IS NULL AND \"RestCarbohydrateGrams\" IS NULL AND \"RestFatGrams\" IS NULL AND \"RestProteinPercent\" IS NULL AND \"RestCarbohydratePercent\" IS NULL AND \"RestFatPercent\" IS NULL) OR (\"RestKilocalories\" > 0 AND \"RestKilocalories\" <= 20000 AND \"RestProteinGrams\" > 0 AND \"RestProteinGrams\" <= 2000 AND \"RestCarbohydrateGrams\" > 0 AND \"RestCarbohydrateGrams\" <= 2000 AND \"RestFatGrams\" > 0 AND \"RestFatGrams\" <= 2000 AND ((\"RestInputMode\" = 'Grams' AND \"RestProteinPercent\" IS NULL AND \"RestCarbohydratePercent\" IS NULL AND \"RestFatPercent\" IS NULL) OR (\"RestInputMode\" = 'Percent' AND \"RestProteinPercent\" > 0 AND \"RestCarbohydratePercent\" > 0 AND \"RestFatPercent\" > 0 AND \"RestProteinPercent\" + \"RestCarbohydratePercent\" + \"RestFatPercent\" = 100)))");
            });
            version.HasKey(item => item.Id);
            version.Property(item => item.Name).HasMaxLength(NutritionLimits.MaxTargetPhaseNameLength).HasDefaultValue("Ziel");
            version.Property(item => item.Category).HasConversion<string>().HasMaxLength(24).HasDefaultValue(NutritionGoalCategory.Custom).HasSentinel((NutritionGoalCategory)(-1));
            version.Property(item => item.InputMode).HasConversion<string>().HasMaxLength(16).HasDefaultValue(NutritionTargetInputMode.Grams).HasSentinel((NutritionTargetInputMode)(-1));
            version.Property(item => item.Kilocalories).HasPrecision(10, 2);
            version.Property(item => item.ProteinGrams).HasPrecision(10, 2);
            version.Property(item => item.CarbohydrateGrams).HasPrecision(10, 2);
            version.Property(item => item.FatGrams).HasPrecision(10, 2);
            version.Property(item => item.SaltGrams).HasPrecision(10, 2);
            version.Property(item => item.FiberGrams).HasPrecision(10, 2);
            version.Property(item => item.ProteinPercent).HasPrecision(5, 2);
            version.Property(item => item.CarbohydratePercent).HasPrecision(5, 2);
            version.Property(item => item.FatPercent).HasPrecision(5, 2);
            version.Property(item => item.RestInputMode).HasConversion<string>().HasMaxLength(16);
            version.Property(item => item.RestKilocalories).HasPrecision(10, 2);
            version.Property(item => item.RestProteinGrams).HasPrecision(10, 2);
            version.Property(item => item.RestCarbohydrateGrams).HasPrecision(10, 2);
            version.Property(item => item.RestFatGrams).HasPrecision(10, 2);
            version.Property(item => item.RestProteinPercent).HasPrecision(5, 2);
            version.Property(item => item.RestCarbohydratePercent).HasPrecision(5, 2);
            version.Property(item => item.RestFatPercent).HasPrecision(5, 2);
            version.Property(item => item.Origin).HasConversion<string>().HasMaxLength(24);
            version.Property(item => item.AlgorithmVersion).HasMaxLength(NutritionLimits.MaxTargetAlgorithmVersionLength);
            version.Property(item => item.Reason).HasMaxLength(NutritionLimits.MaxTargetReasonLength);
            // Deliberately no foreign key: target phases and body goals are separate aggregates, and the history stays
            // when a goal ends.
            version.Property(item => item.BodyGoalId);
            version.Property(item => item.Derivation).HasColumnType(JsonbColumnType);
            version.HasIndex(item => new { item.UserId, item.NutritionTargetScheduleId, item.EffectiveFrom }).IsUnique();
            version.HasOne(item => item.NutritionTargetSchedule)
                .WithMany(schedule => schedule.Versions)
                .HasForeignKey(item => new { item.UserId, item.NutritionTargetScheduleId })
                .HasPrincipalKey(schedule => new { schedule.UserId, schedule.Id })
                .OnDelete(DeleteBehavior.Cascade);
            version.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureIdentity(ModelBuilder modelBuilder)
    {
        modelBuilder.HasDefaultSchema(DatabaseSchemas.Identity);
        modelBuilder.Entity<AppUser>(user =>
        {
            user.ToTable("users", DatabaseSchemas.Identity);
            user.Property(item => item.IsActive).HasDefaultValue(true);
        });
        modelBuilder.Entity<IdentityRole<Guid>>().ToTable("roles", DatabaseSchemas.Identity);
        modelBuilder.Entity<IdentityUserClaim<Guid>>().ToTable("user_claims", DatabaseSchemas.Identity);
        modelBuilder.Entity<IdentityUserLogin<Guid>>().ToTable("user_logins", DatabaseSchemas.Identity);
        modelBuilder.Entity<IdentityUserToken<Guid>>().ToTable("user_tokens", DatabaseSchemas.Identity);
        modelBuilder.Entity<IdentityRoleClaim<Guid>>().ToTable("role_claims", DatabaseSchemas.Identity);
        modelBuilder.Entity<IdentityUserRole<Guid>>().ToTable("user_roles", DatabaseSchemas.Identity);
        // Identity maps passkeys only when its store options request schema version 3, and
        // design-time tooling has no options. The mapping mirrors Identity's own version 3.
        modelBuilder.Entity<IdentityUserPasskey<Guid>>(passkey =>
        {
            passkey.ToTable("user_passkeys", DatabaseSchemas.Identity);
            passkey.HasKey(item => item.CredentialId);
            passkey.Property(item => item.CredentialId).HasMaxLength(1024);
            passkey.HasOne<AppUser>().WithMany().HasForeignKey(item => item.UserId).OnDelete(DeleteBehavior.Cascade);
            passkey.OwnsOne(item => item.Data).ToJson();
        });
        modelBuilder.Entity<AccountInvitation>(invitation =>
        {
            invitation.ToTable("account_invitations", DatabaseSchemas.Identity);
            invitation.HasKey(item => item.Id);
            invitation.Property(item => item.TokenHash).HasColumnType(ByteaColumnType).IsRequired();
            invitation.Property(item => item.Version).IsConcurrencyToken();
            invitation.HasIndex(item => item.UserId).IsUnique();
            invitation.HasIndex(item => item.TokenHash).IsUnique();
            invitation.HasOne(item => item.User)
                .WithOne()
                .HasForeignKey<AccountInvitation>(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
        modelBuilder.Entity<DeviceSession>(session =>
        {
            session.ToTable("device_sessions", DatabaseSchemas.Identity, table =>
            {
                table.HasCheckConstraint("CK_identity_device_sessions_name", "length(trim(\"DeviceName\")) > 0");
                table.HasCheckConstraint(
                    "CK_identity_device_sessions_token_hash",
                    "octet_length(\"RefreshTokenHash\") = 32");
            });
            session.HasKey(item => item.Id);
            session.Property(item => item.Id).ValueGeneratedNever();
            session.Property(item => item.DeviceName).HasMaxLength(100).IsRequired();
            session.Property(item => item.RefreshTokenHash).HasColumnType(ByteaColumnType).IsRequired();
            session.Property(item => item.PreviousRefreshTokenHash).HasColumnType(ByteaColumnType);
            session.Property(item => item.ConnectorClientHash).HasColumnType(ByteaColumnType);
            session.HasIndex(item => item.RefreshTokenHash).IsUnique();
            session.HasIndex(item => item.PreviousRefreshTokenHash).IsUnique();
            session.HasIndex(item => item.UserId);
            session.HasOne(item => item.User)
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
            session.HasMany(item => item.DiscardedTokens)
                .WithOne()
                .HasForeignKey(item => item.SessionId)
                .OnDelete(DeleteBehavior.Cascade);
        });
        modelBuilder.Entity<DeviceSessionDiscardedToken>(discarded =>
        {
            discarded.ToTable("device_session_discarded_tokens", DatabaseSchemas.Identity, table =>
                table.HasCheckConstraint(
                    "CK_identity_device_session_discarded_tokens_hash",
                    "octet_length(\"TokenHash\") = 32"));
            discarded.HasKey(item => item.TokenHash);
            discarded.Property(item => item.TokenHash).HasColumnType(ByteaColumnType);
            discarded.HasIndex(item => item.SessionId);
        });
        modelBuilder.Entity<DeletedAccountSession>(marker =>
        {
            marker.ToTable("deleted_account_sessions", DatabaseSchemas.Identity, table =>
                table.HasCheckConstraint(
                    "CK_identity_deleted_account_sessions_token_hash",
                    "octet_length(\"RefreshTokenHash\") = 32"));
            marker.HasKey(item => item.Id);
            marker.Property(item => item.Id).ValueGeneratedNever();
            marker.Property(item => item.RefreshTokenHash).HasColumnType(ByteaColumnType).IsRequired();
            marker.Property(item => item.PreviousRefreshTokenHash).HasColumnType(ByteaColumnType);
            marker.HasIndex(item => item.RefreshTokenHash).IsUnique();
            marker.HasIndex(item => item.PreviousRefreshTokenHash);
            marker.HasIndex(item => item.DeletedAt);
        });
    }

    private static void ConfigureTrainingSchedule(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<TrainingSchedule>(schedule =>
        {
            schedule.ToTable("training_schedules", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_training_schedules_mode", "\"Mode\" IN ('cycle', 'weekly', 'sequence')");
                table.HasCheckConstraint(
                    "CK_training_schedules_anchor",
                    "(\"Mode\" = 'cycle') = (\"AnchorDate\" IS NOT NULL)");
                table.HasCheckConstraint(
                    "CK_training_schedules_sequence_fields",
                    "(\"Mode\" = 'sequence') OR (\"NextPlanId\" IS NULL AND \"NextSetAtUtc\" IS NULL AND \"WeeklyGoal\" IS NULL)");
                table.HasCheckConstraint(
                    "CK_training_schedules_next_plan",
                    "(\"NextPlanId\" IS NULL) = (\"NextSetAtUtc\" IS NULL)");
                table.HasCheckConstraint(
                    "CK_training_schedules_weekly_goal",
                    "\"WeeklyGoal\" IS NULL OR \"WeeklyGoal\" BETWEEN 1 AND 7");
            });
            schedule.HasKey(item => item.Id);
            schedule.Property(item => item.UserId).ValueGeneratedNever();
            schedule.Property(item => item.Mode)
                .HasConversion(new ValueConverter<TrainingScheduleMode, string>(
                    value => TrainingScheduleModes.ToWireValue(value),
                    value => TrainingScheduleModes.Parse(value)))
                .HasMaxLength(16)
                .IsRequired();
            schedule.Property(item => item.Version).IsConcurrencyToken();
            schedule.HasIndex(item => item.UserId)
                .IsUnique()
                .HasDatabaseName("UX_training_schedules_one_live_per_user")
                .HasFilter("\"DeletedAtUtc\" IS NULL");
            schedule.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<TrainingScheduleSlot>(slot =>
        {
            slot.ToTable("training_schedule_slots", DatabaseSchemas.Training, table =>
                table.HasCheckConstraint("CK_training_schedule_slots_position", PositionNonNegativeCheck));
            slot.HasKey(item => item.Id);
            slot.Property(item => item.UserId).ValueGeneratedNever();
            slot.HasIndex(item => new { item.ScheduleId, item.Position }).IsUnique();
            slot.HasIndex(item => new { item.UserId, item.ScheduleId });
            slot.HasOne<TrainingSchedule>()
                .WithMany()
                .HasForeignKey(item => item.ScheduleId)
                .OnDelete(DeleteBehavior.Cascade);
            slot.HasOne<TrainingPlan>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.PlanId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
            slot.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<TrainingScheduleShift>(shift =>
        {
            shift.ToTable("training_schedule_shifts", DatabaseSchemas.Training, table =>
            {
                table.HasCheckConstraint("CK_training_schedule_shifts_position", PositionNonNegativeCheck);
                table.HasCheckConstraint("CK_training_schedule_shifts_days", "\"Days\" BETWEEN 1 AND 31");
            });
            shift.HasKey(item => item.Id);
            shift.Property(item => item.UserId).ValueGeneratedNever();
            shift.HasIndex(item => new { item.ScheduleId, item.Position }).IsUnique();
            shift.HasIndex(item => new { item.UserId, item.ScheduleId });
            shift.HasOne<TrainingSchedule>()
                .WithMany()
                .HasForeignKey(item => item.ScheduleId)
                .OnDelete(DeleteBehavior.Cascade);
            shift.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<TrainingScheduleDeviation>(exception =>
        {
            exception.ToTable("training_schedule_exceptions", DatabaseSchemas.Training, table =>
                table.HasCheckConstraint("CK_training_schedule_exceptions_position", PositionNonNegativeCheck));
            exception.HasKey(item => item.Id);
            exception.Property(item => item.UserId).ValueGeneratedNever();
            exception.HasIndex(item => new { item.ScheduleId, item.Position }).IsUnique();
            exception.HasIndex(item => new { item.ScheduleId, item.Date, item.PlanId }).IsUnique();
            exception.HasIndex(item => new { item.UserId, item.ScheduleId });
            exception.HasOne<TrainingSchedule>()
                .WithMany()
                .HasForeignKey(item => item.ScheduleId)
                .OnDelete(DeleteBehavior.Cascade);
            exception.HasOne<TrainingPlan>()
                .WithMany()
                .HasForeignKey(item => new { item.UserId, item.PlanId })
                .HasPrincipalKey(item => new { item.UserId, item.Id })
                .OnDelete(DeleteBehavior.Restrict);
            exception.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(item => item.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ConfigureTrainingBreaksAndGoals(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<TrainingScheduleBreak>(item =>
        {
            item.ToTable("training_schedule_breaks", DatabaseSchemas.Training, table =>
                table.HasCheckConstraint("CK_training_schedule_breaks_period", "\"ThroughDate\" >= \"FromDate\""));
            item.HasKey(entity => entity.Id);
            item.Property(entity => entity.UserId).ValueGeneratedNever();
            item.HasIndex(entity => new { entity.ScheduleId, entity.FromDate }).IsUnique();
            item.HasIndex(entity => new { entity.UserId, entity.ScheduleId });
            item.HasOne<TrainingSchedule>()
                .WithMany()
                .HasForeignKey(entity => entity.ScheduleId)
                .OnDelete(DeleteBehavior.Cascade);
            item.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(entity => entity.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });

        modelBuilder.Entity<TrainingScheduleGoalPeriod>(item =>
        {
            item.ToTable("training_schedule_goal_periods", DatabaseSchemas.Training, table =>
                table.HasCheckConstraint(
                    "CK_training_schedule_goal_periods_goal", "\"Goal\" IS NULL OR \"Goal\" BETWEEN 1 AND 7"));
            item.HasKey(entity => entity.Id);
            item.Property(entity => entity.UserId).ValueGeneratedNever();
            item.HasIndex(entity => new { entity.ScheduleId, entity.ThroughWeek }).IsUnique();
            item.HasIndex(entity => new { entity.UserId, entity.ScheduleId });
            item.HasOne<TrainingSchedule>()
                .WithMany()
                .HasForeignKey(entity => entity.ScheduleId)
                .OnDelete(DeleteBehavior.Cascade);
            item.HasOne<AppUser>()
                .WithMany()
                .HasForeignKey(entity => entity.UserId)
                .OnDelete(DeleteBehavior.Cascade);
        });
    }

    private static void ApplyStorageConventions(IMutableModel model)
    {
        foreach (IMutableProperty property in model.GetEntityTypes().SelectMany(entity => entity.GetProperties()))
        {
            Type propertyType = Nullable.GetUnderlyingType(property.ClrType) ?? property.ClrType;
            ApplyTypeConvention(property, propertyType);
            ApplyNamedConvention(property, propertyType);
        }
    }

    private static void ApplyTypeConvention(IMutableProperty property, Type propertyType)
    {
        if (propertyType == typeof(Guid))
        {
            property.SetColumnType("uuid");
        }
        else if (propertyType == typeof(DateTime) || propertyType == typeof(DateTimeOffset))
        {
            property.SetColumnType("timestamp with time zone");
        }
        else if (propertyType == typeof(DateOnly))
        {
            property.SetColumnType("date");
        }
    }

    private static void ApplyNamedConvention(IMutableProperty property, Type propertyType)
    {
        if (property.Name == "UserId" && propertyType == typeof(Guid))
        {
            property.IsNullable = false;
            property.ValueGenerated = ValueGenerated.Never;
        }

        if (property.Name == "Version" && propertyType == typeof(long))
        {
            property.SetColumnType("bigint");
            property.IsConcurrencyToken = true;
        }
    }

    private void ApplyUserQueryFilters(ModelBuilder modelBuilder)
    {
        Expression<Func<Guid>> currentUserId = () => CurrentUserId;

        foreach (Type clrType in modelBuilder.Model.GetEntityTypes()
                     .Where(entity => typeof(IUserOwnedEntity).IsAssignableFrom(entity.ClrType))
                     .Select(entityType => entityType.ClrType))
        {
            ParameterExpression entity = Expression.Parameter(clrType, "entity");
            MemberExpression owner = Expression.Property(entity, nameof(IUserOwnedEntity.UserId));
            LambdaExpression filter = Expression.Lambda(Expression.Equal(owner, currentUserId.Body), entity);
            modelBuilder.Entity(clrType).HasQueryFilter(filter);
        }
    }
}
