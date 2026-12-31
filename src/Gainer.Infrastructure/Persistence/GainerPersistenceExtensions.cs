using Microsoft.EntityFrameworkCore;
using Gainer.Core.Access;
using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using Gainer.Core.Sync;
using Gainer.Core.Insights;
using Gainer.Core.Ai;
using Gainer.Core.Memory;
using Gainer.Infrastructure.Ai;
using Gainer.Infrastructure.Memory;
using Gainer.Infrastructure.Integrations;
using Gainer.Core.Integrations;
using Gainer.Infrastructure.Training;
using Gainer.Infrastructure.Catalog;
using Gainer.Infrastructure.Http;
using Gainer.Infrastructure.Nutrition;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using Gainer.Core.Feedback;
using Gainer.Infrastructure.Feedback;
using Gainer.Core.Sharing;
using Gainer.Core.Usage;
using Gainer.Infrastructure.Sharing;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Registers PostgreSQL persistence for the application.</summary>
public static class GainerPersistenceExtensions
{
    private const string DefaultConnectionName = "gainer-db";
    private const string OpenAiBaseAddress = "https://api.openai.com/";

    /// <summary>Adds the shared application database context.</summary>
    public static IHostApplicationBuilder AddGainerPersistence(
        this IHostApplicationBuilder builder,
        string connectionName = DefaultConnectionName)
    {
        builder.Services.AddSingleton<UtcTimestampInterceptor>();
        builder.Services.AddScoped<UserOwnershipInterceptor>();
        builder.Services.AddScoped<IAccountInvitationService, AccountInvitationService>();
        builder.Services.Configure<DeviceSessionOptions>(
            builder.Configuration.GetSection(DeviceSessionOptions.SectionName));
        builder.Services.AddScoped<IDeviceSessionService, DeviceSessionService>();
        // The account services see only the Identity tables of the same scoped context, never fitness data.
        builder.Services.AddScoped<IdentityDbContext<AppUser, IdentityRole<Guid>, Guid>>(
            services => services.GetRequiredService<AppDbContext>());
        builder.Services.AddScoped<IAccountStatusService, AccountStatusService>();
        builder.Services.AddScoped<IAccountDeletionService, AccountDeletionService>();
        builder.Services.AddScoped<IAccountDirectoryService, AccountDirectoryService>();
        builder.Services.AddScoped<IBodyGoalMutationHandler, BodyGoalMutationHandler>();
        builder.Services.AddScoped<IDailyCheckInMutationHandler, DailyCheckInMutationHandler>();
        builder.Services.AddScoped<IBodyTrackingQueries, BodyTrackingQueries>();
        builder.Services.AddScoped<INutritionDayMutationHandler, NutritionDayMutationHandler>();
        builder.Services.AddScoped<INutritionQueries, NutritionQueries>();
        builder.Services.AddScoped<ISmartNutritionQueries, SmartNutritionQueries>();
        builder.Services.AddScoped<IReusableMealMutationHandler, ReusableMealMutationHandler>();
        builder.Services.AddScoped<ISavedFoodMutationHandler, SavedFoodMutationHandler>();
        builder.Services.AddScoped<ISavedFoodQueries, SavedFoodQueries>();
        builder.Services.AddScoped<ICardioTemplateMutationHandler, CardioTemplateMutationHandler>();
        builder.Services.AddScoped<ICardioTemplateQueries, CardioTemplateQueries>();
        builder.Services.AddScoped<INutritionDayTemplateMutationHandler, NutritionDayTemplateMutationHandler>();
        builder.Services.AddScoped<IWaterIntakeMutationHandler, WaterIntakeMutationHandler>();
        builder.Services.AddScoped<IWaterIntakeQueries, WaterIntakeQueries>();
        builder.Services.AddScoped<IDailyActivityMutationHandler, DailyActivityMutationHandler>();
        builder.Services.AddScoped<IDailyActivityQueries, DailyActivityQueries>();
        builder.Services.AddScoped<IDailyRecoveryMutationHandler, DailyRecoveryMutationHandler>();
        builder.Services.AddScoped<IRecoveryQueries, RecoveryQueries>();
        builder.Services.AddScoped<IBodyMeasurementMutationHandler, BodyMeasurementMutationHandler>();
        builder.Services.AddScoped<IBodyMeasurementQueries, BodyMeasurementQueries>();
        builder.Services.AddScoped<IActivitySuggestionQueries, ActivitySuggestionQueries>();
        builder.Services.AddScoped<IUserProfileMutationHandler, UserProfileMutationHandler>();
        builder.Services.AddScoped<IUserProfileQueries, UserProfileQueries>();
        builder.Services.AddScoped<ITrainingRestSettingsMutationHandler, TrainingRestSettingsMutationHandler>();
        builder.Services.AddScoped<ITrainingRestSettingsQueries, TrainingRestSettingsQueries>();
        builder.Services.AddScoped<INutritionDayTemplateQueries, NutritionDayTemplateQueries>();
        builder.Services.AddScoped<INutritionTargetScheduleMutationHandler, NutritionTargetScheduleMutationHandler>();
        builder.Services.AddScoped<IExerciseCatalogQueries, ExerciseCatalogQueries>();
        builder.Services.AddScoped<IExerciseResolver, ExerciseCatalogQueries>();
        builder.Services.AddScoped<IMobilityCatalogQueries, MobilityCatalogQueries>();
        builder.Services.AddScoped<ICustomExerciseMutationHandler, CustomExerciseMutationHandler>();
        builder.Services.AddScoped<IExerciseMuscleCorrector, ExerciseMuscleCorrector>();
        builder.Services.AddScoped<Gainer.Core.Connectors.IConnectorWriter, ConnectorWriter>();
        builder.Services.AddScoped<ITrainingPlanMutationHandler, TrainingPlanMutationHandler>();
        builder.Services.AddScoped<ITrainingPlanQueries, TrainingPlanQueries>();
        builder.Services.AddScoped<ITrainingScheduleMutationHandler, TrainingScheduleMutationHandler>();
        builder.Services.AddScoped<IWorkoutMutationHandler, WorkoutMutationHandler>();
        builder.Services.AddScoped<ICardioSessionMutationHandler, CardioSessionMutationHandler>();
        builder.Services.AddScoped<ICardioSessionQueries, CardioSessionQueries>();
        builder.Services.AddScoped<ICardioTrackStore, CardioTrackStore>();
        builder.Services.AddScoped<IWorkoutHistoryQueries, WorkoutHistoryQueries>();
        builder.Services.AddScoped<ISyncMutationExecutor, SyncMutationExecutor>();
        builder.Services.AddScoped<ISyncMutationProcessor, SyncMutationProcessor>();
        builder.Services.AddScoped<ISyncChangeFeed, SyncChangeFeed>();
        builder.Services.AddScoped<IAccountDataExport, AccountDataExportQuery>();
        builder.Services.AddScoped<ISyncClientRegistry, SyncClientRegistry>();
        builder.Services.AddScoped<ISyncHandoverService, SyncHandoverService>();
        builder.Services.AddScoped<IInsightQueries, InsightQueries>();
        builder.Services.AddScoped<IWorkoutSummaryQueries, InsightQueries>();
        builder.Services.AddScoped<ITrainingAnalysisQueries, TrainingAnalysisQueries>();
        builder.Services.AddScoped<ITrainingScheduleQueries, TrainingScheduleQueries>();
        builder.Services.AddScoped<IWeekReviewQueries, WeekReviewQueries>();
        builder.Services.AddScoped<IUserMemory, UserMemoryStore>();
        builder.Services.AddScoped<IFeedbackService, FeedbackStore>();
        builder.Services.AddScoped<IFeedbackReviewService, FeedbackReviewService>();
        builder.Services.AddScoped<IFeedbackRetention, FeedbackRetention>();
        builder.Services.AddScoped<IShareLinkStore, ShareLinkStore>();
        builder.Services.AddScoped<ISharedPageLookup, SharedPageLookup>();
        builder.Services.AddScoped<IShareLinkRetention, ShareLinkRetention>();
        builder.Services.AddScoped<IShareTrainingSource, ShareTrainingSource>();
        builder.Services.AddScoped<IAiConsents, AiConsentStore>();
        builder.Services.AddScoped<IHealthConsents, HealthConsentStore>();
        builder.Services.AddScoped<IAccountDeletionRequests, AccountDeletionRequestStore>();
        builder.Services.Configure<OpenAiProviderOptions>(builder.Configuration.GetSection(OpenAiProviderOptions.SectionName));
        builder.Services.AddHttpClient<IOpenAiResponsesProvider, OpenAiResponsesProvider>(client =>
            client.BaseAddress = new Uri(OpenAiBaseAddress))
            .AddProviderResilience(static services => services.GetRequiredService<IOptions<OpenAiProviderOptions>>().Value.TimeoutSeconds);
        builder.Services.Configure<MealEstimationOptions>(builder.Configuration.GetSection(MealEstimationOptions.SectionName));
        builder.Services.Configure<MealImageOptions>(builder.Configuration.GetSection(MealImageOptions.SectionName));
        builder.Services.AddSingleton<IMealEstimationQuota, MealEstimationQuota>();
        builder.Services.AddScoped<IMealImageSanitizer, MealImageSanitizer>();
        builder.Services.AddScoped<IMealEstimator, OpenAiMealEstimator>();
        builder.Services.AddScoped<INutritionLabelScanner, OpenAiNutritionLabelScanner>();
        builder.Services.Configure<MuscleSuggestionOptions>(builder.Configuration.GetSection(MuscleSuggestionOptions.SectionName));
        builder.Services.AddSingleton<IMuscleSuggestionQuota, MuscleSuggestionQuota>();
        builder.Services.AddScoped<IMuscleSuggester, OpenAiMuscleSuggester>();
        builder.Services.Configure<TrainingImportOptions>(builder.Configuration.GetSection(TrainingImportOptions.SectionName));
        builder.Services.AddSingleton<ITrainingImportQuota, TrainingImportQuota>();
        builder.Services.AddScoped<ITrainingScreenshotImporter, OpenAiTrainingScreenshotImporter>();
        builder.Services.Configure<OpenFoodFactsOptions>(builder.Configuration.GetSection(OpenFoodFactsOptions.SectionName));
        builder.Services.TryAddSingleton<OpenFoodFactsCatalogState>();
        builder.Services.AddHttpClient<IExternalFoodCatalog, OpenFoodFactsCatalog>()
            .AddProviderResilience(static services => services.GetRequiredService<IOptions<OpenFoodFactsOptions>>().Value.TimeoutSeconds);
        builder.Services.AddScoped<IChangeCollector, ChangeCollector>();
        builder.Services.TryAddScoped<BackgroundUserScope>();
        builder.Services.Configure<StravaOptions>(builder.Configuration.GetSection(StravaOptions.SectionName));
        builder.Services.AddHttpClient<IStravaApiClient, StravaApiClient>()
            .AddProviderResilience(static services => services.GetRequiredService<IOptions<StravaOptions>>().Value.TimeoutSeconds);
        builder.Services.TryAddSingleton<StravaExportSignal>();
        builder.Services.TryAddSingleton<UsageCounters>();
        builder.Services.AddScoped<StravaTokenVault>();
        builder.Services.AddScoped<StravaAuthorizationState>();
        builder.Services.AddScoped<StravaIntegrationCollaborators>();
        builder.Services.AddScoped<IStravaIntegrationService, StravaIntegrationService>();
        builder.Services.AddScoped<StravaExportProcessor>();
        builder.Services.AddDbContext<AppDbContext>((serviceProvider, options) =>
        {
            string connectionString = ResolveConnectionString(builder.Configuration, connectionName)
                ?? throw new InvalidOperationException(
                    $"The database connection is not configured. Set ConnectionStrings:{connectionName}, or make Database:PasswordFile point to a readable, non-empty file.");
            options.UseNpgsql(connectionString, npgsql => npgsql.MigrationsHistoryTable(
                DatabaseSchemaVersion.MigrationHistoryTable,
                DatabaseSchemaVersion.MigrationHistorySchema));
            options.AddInterceptors(
                serviceProvider.GetRequiredService<UtcTimestampInterceptor>(),
                serviceProvider.GetRequiredService<UserOwnershipInterceptor>());
        });

        return builder;
    }

    /// <summary>
    /// Resolves the connection string from configuration or from the configured password file.
    /// Returns <see langword="null"/> when no usable connection is configured, that is when the password file is missing, unreadable or empty.
    /// </summary>
    internal static string? ResolveConnectionString(IConfiguration configuration, string connectionName)
    {
        string? direct = configuration.GetConnectionString(connectionName);
        string? passwordFile = configuration["Database:PasswordFile"];
        if (string.IsNullOrWhiteSpace(passwordFile)) return direct;
        string password;
        try
        {
            password = File.ReadAllText(passwordFile).Trim();
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            return null;
        }

        if (string.IsNullOrWhiteSpace(password)) return null;
        return new Npgsql.NpgsqlConnectionStringBuilder
        {
            Host = configuration["Database:Host"] ?? "postgres",
            Port = configuration.GetValue("Database:Port", 5432),
            Database = configuration["Database:Name"] ?? "gainer",
            Username = configuration["Database:Username"] ?? "gainer",
            Password = password,
            Pooling = true,
        }.ConnectionString;
    }
}
