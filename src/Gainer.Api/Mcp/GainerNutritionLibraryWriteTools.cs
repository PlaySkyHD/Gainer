using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Connectors;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Day templates, saved meals and nutrition targets for connected assistants with write permission.</summary>
[McpServerToolType]
public sealed class GainerNutritionLibraryWriteTools(
    IConnectorWriter writer,
    INutritionQueries nutrition,
    ISmartNutritionQueries smartNutrition,
    INutritionDayTemplateQueries templates,
    FoodSources foods,
    CalculatedTargetPlanner planner,
    ConnectorConfirmations confirmations,
    IUserContext userContext,
    TimeProvider timeProvider)
{
    private const string ConfirmHint = " Changing or deleting existing data needs the user's confirmation: the first " +
        "call changes nothing and returns a summary and a confirmationToken (unless the client asks the user itself); " +
        "show the summary, and only after the user agrees call again with the same arguments and the token. Only on " +
        "the user's explicit request.";

    [McpServerTool(Name = "save_day_template", Title = "Tagesvorlage speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Creates a nutrition day template from the entries of a logged local day (fromDate), or changes an " +
        "existing template (templateId from list_day_templates): new name, day type (Training, Rest or None) or the " +
        "entries of another day." + ConfirmHint)]
    public async Task<WriteResult<DayTemplateResult>> SaveDayTemplate(
        RequestContext<CallToolRequestParams> request,
        [Description("Name of the template; required for a new one.")] string? name = null,
        [Description("Local day whose entries the template takes (YYYY-MM-DD); required for a new one.")] DateOnly? fromDate = null,
        [Description("Day type the template is meant for: Training, Rest or None.")] string? dayKind = null,
        [Description("ID of an existing template to change.")] Guid? templateId = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        NutritionDayTemplateSnapshot? existing = await FindTemplateAsync(templateId, cancellationToken);
        if (existing is null && (string.IsNullOrWhiteSpace(name) || fromDate is null))
        {
            throw new McpException("A new template needs name and fromDate.");
        }

        DateOnly? source = fromDate is null ? null : McpWrites.Day(timeProvider, fromDate);
        NutritionDayKind? kind = dayKind is null ? existing?.DayKind : ParseKind(dayKind);
        string finalName = string.IsNullOrWhiteSpace(name) ? existing!.Name : name.Trim();
        if (existing is not null &&
            confirmations.Check<DayTemplateResult>(
                request,
                UserId(),
                string.Join('|', existing.TemplateId, existing.Version, finalName, kind, source),
                TemplateQuestion(existing, finalName, kind, source),
                confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            IReadOnlyList<NutritionEntryInput> entries = await TemplateEntriesAsync(source, existing, token);
            NutritionDayTemplateSnapshot saved = await session.SaveNutritionDayTemplateAsync(
                existing?.TemplateId ?? Guid.NewGuid(), existing?.Version ?? 0, finalName, kind, entries, token);
            return new WriteResult<DayTemplateResult>(WriteStatus.Done, $"Tagesvorlage „{saved.Name}“ gespeichert.",
                Result: new DayTemplateResult(saved.TemplateId, saved.Name, saved.DayKind, saved.Totals,
                    saved.Entries.Select(GainerNutritionTools.Entry).ToList()));
        }, cancellationToken));
    }

    private async Task<NutritionDayTemplateSnapshot?> FindTemplateAsync(Guid? templateId, CancellationToken cancellationToken) =>
        templateId is { } id
            ? (await templates.ListAsync(cancellationToken)).FirstOrDefault(item => item.TemplateId == id)
                ?? throw new McpException("No day template with this ID.")
            : null;

    private static string TemplateQuestion(
        NutritionDayTemplateSnapshot existing,
        string finalName,
        NutritionDayKind? kind,
        DateOnly? source) =>
        $"Tagesvorlage „{existing.Name}“ ändern" +
        (finalName != existing.Name ? $" (neuer Name „{finalName}“)" : string.Empty) +
        (kind != existing.DayKind ? $" (Tagesart {KindText(existing.DayKind)} → {KindText(kind)})" : string.Empty) +
        (source is { } day ? $" und durch die Einträge vom {McpWrites.Date(day)} ersetzen" : string.Empty) + "?";

    /// <summary>The entries of the logged day with new IDs (the day keeps its own), or the template's current entries.</summary>
    private async Task<IReadOnlyList<NutritionEntryInput>> TemplateEntriesAsync(
        DateOnly? source,
        NutritionDayTemplateSnapshot? existing,
        CancellationToken cancellationToken)
    {
        if (source is not { } day)
        {
            return existing!.Entries.Select(entry => GainerNutritionWriteTools.Input(
                entry.EntryId, entry.Meal, entry.Position, GainerNutritionWriteTools.Amount(entry))).ToList();
        }

        NutritionDaySnapshot logged = await nutrition.GetDayAsync(day, cancellationToken)
            ?? throw new McpException("Nothing is logged on fromDate.");
        return logged.Entries.Select(entry => GainerNutritionWriteTools.Input(
            Guid.NewGuid(), entry.Meal, entry.Position, GainerNutritionWriteTools.Amount(entry))).ToList();
    }

    [McpServerTool(Name = "delete_day_template", Title = "Tagesvorlage löschen", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Deletes a nutrition day template (ID from list_day_templates); logged days stay unchanged." + ConfirmHint)]
    public async Task<WriteResult<DayTemplateResult>> DeleteDayTemplate(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the template.")] Guid templateId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        NutritionDayTemplateSnapshot existing = (await templates.ListAsync(cancellationToken))
            .FirstOrDefault(item => item.TemplateId == templateId)
            ?? throw new McpException("No day template with this ID.");
        if (confirmations.Check<DayTemplateResult>(request, UserId(), $"{templateId}|{existing.Version}",
            $"Tagesvorlage „{existing.Name}“ löschen?", confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            await session.DeleteNutritionDayTemplateAsync(templateId, existing.Version, token);
            return new WriteResult<DayTemplateResult>(WriteStatus.Done, $"Tagesvorlage „{existing.Name}“ gelöscht.");
        }, cancellationToken));
    }

    [McpServerTool(Name = "save_saved_meal", Title = "Gericht speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Creates a saved meal or changes one (savedMealId from list_saved_meals). Components come either from " +
        "a logged meal (fromDate with fromMeal) or as a list; each listed component has exactly one source like " +
        "log_food (barcode, recentEntryId, savedFoodId, or name with kcalPer100g) and grams or pieces. Name, description and " +
        "standard portion (0.01 to 100, default 1) and preparationNotes (multi-line, at most 4000 characters, empty " +
        "clears it) are optional when changing; omitted values stay as they are." + ConfirmHint)]
    public async Task<WriteResult<SavedMealResult>> SaveSavedMeal(
        RequestContext<CallToolRequestParams> request,
        [Description("Name; required for a new meal.")] string? name = null,
        [Description("Description.")] string? description = null,
        [Description("Standard portion when logging, 0.01 to 100.")] decimal? standardPortion = null,
        [Description("Components with their source and amount.")] IReadOnlyList<SavedMealComponentInput>? components = null,
        [Description("Preparation notes, e.g. oven temperature and time; multi-line, at most 4000 characters; empty clears them.")] string? preparationNotes = null,
        [Description("Local day of a logged meal to take the components from (YYYY-MM-DD).")] DateOnly? fromDate = null,
        [Description("Meal of fromDate: Breakfast, Lunch, Dinner or Snacks.")] MealType? fromMeal = null,
        [Description("ID of an existing saved meal to change.")] Guid? savedMealId = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        ReusableMealSnapshot? existing = savedMealId is { } id
            ? await smartNutrition.GetReusableMealAsync(id, cancellationToken) ?? throw new McpException("No saved meal with this ID.")
            : null;
        IReadOnlyList<FoodAmount>? items = await ComponentsAsync(components, fromDate, fromMeal, cancellationToken);
        if (existing is null && (string.IsNullOrWhiteSpace(name) || items is null))
        {
            throw new McpException("A new saved meal needs a name and components or fromDate with fromMeal.");
        }

        string finalName = string.IsNullOrWhiteSpace(name) ? existing!.Name : name.Trim();
        if (existing is not null)
        {
            string question = SavedMealQuestion(existing.Name, items?.Count, preparationNotes is not null);
            string operation = string.Join('|', existing.ReusableMealId, existing.Version, finalName, description,
                standardPortion?.ToString(CultureInfo.InvariantCulture),
                preparationNotes,
                items is null ? string.Empty : string.Join(';', items.Select(Describe)));
            if (confirmations.Check<SavedMealResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
            {
                return pending;
            }
        }

        // Components from saved foods need a writer that knows saved foods, as every write of them.
        int protocol = components?.Any(component => component.SavedFoodId is not null) == true
            ? SyncResourceProtocol.ProtocolThirteen
            : SyncResourceProtocol.ProtocolSix;
        return await McpWrites.RunAsync(() => writer.WriteAsync(protocol, async (session, token) =>
        {
            IEnumerable<ReusableMealComponentDraft> drafts = items is null
                ? existing!.Components
                : items.Select((item, position) => ReusableMealComponentDraft.Create(
                    Guid.NewGuid(), position, item.Name, item.Grams, item.Per100Grams,
                    new NutritionItemDetails(item.Brand, item.Source, item.Portion)));
            ReusableMealDraft meal = ReusableMealDraft.Create(
                finalName,
                description ?? existing?.Description,
                standardPortion ?? existing?.StandardPortion ?? 1m,
                drafts,
                preparationNotes ?? existing?.PreparationNotes);
            ReusableMealSnapshot saved = await session.SaveReusableMealAsync(
                existing?.ReusableMealId ?? Guid.NewGuid(), existing?.Version ?? 0, meal, token);
            return new WriteResult<SavedMealResult>(WriteStatus.Done, $"Gericht „{saved.Name}“ gespeichert.", Result: Meal(saved));
        }, cancellationToken));
    }

    private static string SavedMealQuestion(string name, int? replacedComponents, bool changesNotes) =>
        $"Gericht „{name}“ ändern" +
        (replacedComponents is { } count ? $" ({count} Komponenten ersetzen)" : string.Empty) +
        (changesNotes ? " (Zubereitung ändern)" : string.Empty) + "?";

    [McpServerTool(Name = "archive_saved_meal", Title = "Gericht archivieren", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Archives a saved meal (ID from list_saved_meals), as in the app; logged days stay unchanged." + ConfirmHint)]
    public async Task<WriteResult<SavedMealResult>> ArchiveSavedMeal(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the saved meal.")] Guid savedMealId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        ReusableMealSnapshot existing = await smartNutrition.GetReusableMealAsync(savedMealId, cancellationToken)
            ?? throw new McpException("No saved meal with this ID.");
        if (existing.Status == ReusableMealStatus.Archived)
        {
            return new WriteResult<SavedMealResult>(WriteStatus.Unchanged, "Das Gericht ist schon archiviert.", Result: Meal(existing));
        }

        if (confirmations.Check<SavedMealResult>(request, UserId(), $"{savedMealId}|{existing.Version}",
            $"Gericht „{existing.Name}“ archivieren?", confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            ReusableMealSnapshot saved = await session.ArchiveReusableMealAsync(savedMealId, existing.Version, token);
            return new WriteResult<SavedMealResult>(WriteStatus.Done, $"Gericht „{saved.Name}“ archiviert.", Result: Meal(saved));
        }, cancellationToken));
    }

    [McpServerTool(Name = "set_nutrition_targets", Title = "Ernährungsziel setzen", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Sets a new nutrition target from a local day on (default today, at most 7 days ahead): kcal and " +
        "protein, carbohydrates and fat in grams, optionally fiber, salt and a separate rest-day target. The target " +
        "running before ends the day before; targets that start on or after that day are replaced. activityAdjustment " +
        "true adjusts each day's kcal target to yesterday's active energy from Apple Health (activity-adjustment-v1, " +
        "see get_nutrition_days); without it the new target has the adjustment off, so pass the value of the running " +
        "target from get_nutrition_targets to keep it. As in the app, a calculated target given again with the same " +
        "values (kcal, macros, rest day, fiber, salt) stays calculated with its name, reason and derivation, and only " +
        "the activity adjustment changes; with the same adjustment too, nothing is saved (status Unchanged) and planned " +
        "targets stay. Set targets only when the user asks for these numbers; do not invent them." + ConfirmHint)]
    public async Task<WriteResult<NutritionTargetsResult>> SetNutritionTargets(
        RequestContext<CallToolRequestParams> request,
        [Description("kcal per day.")] decimal kcal,
        [Description("Protein in g per day.")] decimal protein,
        [Description("Carbohydrates in g per day.")] decimal carbs,
        [Description("Fat in g per day.")] decimal fat,
        [Description("First local day of the target (YYYY-MM-DD), default today.")] DateOnly? effectiveFrom = null,
        [Description("Fiber in g per day.")] decimal? fiber = null,
        [Description("Salt in g per day.")] decimal? salt = null,
        [Description("Rest-day kcal; with all four rest-day values the rest-day target applies on rest days.")] decimal? restKcal = null,
        [Description("Rest-day protein in g.")] decimal? restProtein = null,
        [Description("Rest-day carbohydrates in g.")] decimal? restCarbs = null,
        [Description("Rest-day fat in g.")] decimal? restFat = null,
        [Description("Name of the phase, e.g. „Diät Frühjahr“.")] string? name = null,
        [Description("Goal of the phase: Custom, Cut, Maintenance or Bulk.")] NutritionGoalCategory category = NutritionGoalCategory.Custom,
        [Description("Activity adjustment of the kcal target from yesterday's active energy; default off.")] bool? activityAdjustment = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        var target = new TargetRequest(
            TargetStart(effectiveFrom),
            new NutritionMacroTargets(kcal, protein, carbs, fat),
            RestTargets(restKcal, restProtein, restCarbs, restFat),
            fiber,
            salt,
            string.IsNullOrWhiteSpace(name) ? "Ziel" : name.Trim(),
            category,
            activityAdjustment ?? false);
        NutritionTargetScheduleSnapshot? schedule = await smartNutrition.GetNutritionTargetScheduleAsync(cancellationToken);
        NutritionTargetVersionDraft? running = NutritionTargetWrites.VersionOn(schedule, target.From);
        NutritionTargetVersionDraft? kept = NutritionTargetWrites.KeptCalculated(running, NewVersion(target));
        if (NutritionTargetWrites.Unchanged(running, kept))
        {
            // Before RequireReplaceable: nothing is written, so a planned target from tomorrow must not block it.
            return new WriteResult<NutritionTargetsResult>(WriteStatus.Unchanged,
                "Das berechnete Ziel gilt schon mit diesen Werten und diesem Aktivitätsausgleich.",
                Result: Targets(schedule!));
        }

        NutritionTargetWrites.RequireReplaceable(
            schedule, target.From, timeProvider.GetUtcNow().UtcDateTime, NutritionTargetWrites.LaterStartAdvice);
        bool keepsCalculated = kept is not null;
        if (confirmations.Check<NutritionTargetsResult>(
            request,
            UserId(),
            string.Join('|', schedule?.Version, target),
            TargetQuestion(target, schedule, McpDates.Today(timeProvider), running, keepsCalculated),
            confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(TargetProtocol(target, keepsCalculated), async (session, token) =>
        {
            NutritionTargetScheduleSnapshot? current = await smartNutrition.GetNutritionTargetScheduleAsync(token);
            if (current?.Version != schedule?.Version)
            {
                throw new McpException("The targets changed since the confirmation; call again without the token.");
            }

            NutritionTargetVersionDraft requested = NewVersion(target);
            NutritionTargetVersionDraft version =
                NutritionTargetWrites.KeptCalculated(NutritionTargetWrites.VersionOn(current, target.From), requested) ??
                requested;
            NutritionTargetsResult saved = await SaveTargetAsync(session, current, version, token);
            return new WriteResult<NutritionTargetsResult>(
                WriteStatus.Done, $"Ernährungsziel ab {McpWrites.Date(target.From)} gesetzt.", Result: saved);
        }, cancellationToken));
    }

    [McpServerTool(Name = "apply_calculated_nutrition_targets", Title = "Berechnetes Kalorienziel übernehmen",
        ReadOnly = false, Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Calculates the targets again like preview_nutrition_targets (same arguments) and saves them from " +
        "today on as a calculated target phase with reason, body goal, derivation and the activity adjustment setting " +
        "of today's target: the running target ends " +
        "yesterday, a target of today and planned later ones are replaced; a planned target from tomorrow that has " +
        "already begun for the server blocks it until that day. Only when the user explicitly asks to " +
        "calculate or recalculate their calorie target: call preview_nutrition_targets first and show its result. " +
        "Every call needs the user's confirmation: the first one changes nothing and returns a summary and a " +
        "confirmationToken (unless the client asks the user itself); show the summary, and only after the user agrees " +
        "call again with the same arguments and the token. Changed values need a new confirmation.")]
    public async Task<WriteResult<NutritionTargetsResult>> ApplyCalculatedNutritionTargets(
        RequestContext<CallToolRequestParams> request,
        [Description(CalculationArguments.ModeHelp)] EnergyMode? mode = null,
        [Description(CalculationArguments.PalLevelHelp)] EnergyPalLevel? palLevel = null,
        [Description(CalculationArguments.DailyActivityLevelHelp)] EnergyDailyActivityLevel? dailyActivityLevel = null,
        [Description(CalculationArguments.SessionsHelp)] IReadOnlyList<EnergySessionArgument>? sessions = null,
        [Description(CalculationArguments.RateHelp)] EnergyRate? rate = null,
        [Description(CalculationArguments.ProteinHelp)] double? proteinGPerKg = null,
        [Description(CalculationArguments.WeightHelp)] double? weightKg = null,
        [Description(CalculationArguments.RatePercentHelp)] int? ratePercent = null,
        [Description(CalculationArguments.BodyFatHelp)] double? bodyFatPercent = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        var arguments = new CalculationArguments(
            mode, palLevel, dailyActivityLevel, sessions, rate, proteinGPerKg, weightKg, ratePercent, bodyFatPercent);
        CalculatedTargetPlan plan = await planner.PlanAsync(arguments, cancellationToken);
        NutritionTargetScheduleSnapshot? schedule = await smartNutrition.GetNutritionTargetScheduleAsync(cancellationToken);
        NutritionTargetWrites.RequireReplaceable(
            schedule, plan.Today, timeProvider.GetUtcNow().UtcDateTime, NutritionTargetWrites.CalculatedAdvice);
        string operation = NutritionTargetWrites.Operation(schedule, plan);
        if (confirmations.Check<NutritionTargetsResult>(
            request, UserId(), operation, NutritionTargetWrites.Question(schedule, plan), confirmationToken) is { } pending)
        {
            return pending;
        }

        // Older apps do not know the derivation of a calculated target and would drop it, nor a kept adjustment.
        int minimumProtocol = NutritionTargetWrites.ActivityAdjustmentOn(schedule, plan.Today)
            ? SyncResourceProtocol.ProtocolSixteen
            : SyncResourceProtocol.ProtocolEight;
        return await McpWrites.RunAsync(() => writer.WriteAsync(minimumProtocol, async (session, token) =>
        {
            NutritionTargetScheduleSnapshot? current = await smartNutrition.GetNutritionTargetScheduleAsync(token);
            CalculatedTargetPlan latest = await planner.PlanAsync(arguments, token);
            if (NutritionTargetWrites.Operation(current, latest) != operation)
            {
                throw new McpException(TrainingWrites.ChangedSinceConfirmation);
            }

            NutritionTargetVersionDraft calculated = NutritionTargetWrites.CalculatedVersion(latest);
            NutritionTargetsResult saved = await SaveTargetAsync(session, current, calculated with
            {
                ActivityAdjustment = NutritionTargetWrites.ActivityAdjustmentOn(current, latest.Today),
            }, token);
            return new WriteResult<NutritionTargetsResult>(WriteStatus.Done,
                $"Berechnetes Kalorienziel ab heute übernommen: {NutritionTargetWrites.TargetText(latest)}.",
                Result: saved);
        }, cancellationToken));
    }

    private static async Task<NutritionTargetsResult> SaveTargetAsync(
        IConnectorWriteSession session,
        NutritionTargetScheduleSnapshot? current,
        NutritionTargetVersionDraft version,
        CancellationToken cancellationToken)
    {
        NutritionTargetScheduleSnapshot saved = await session.SaveNutritionTargetScheduleAsync(
            current?.NutritionTargetScheduleId ?? Guid.NewGuid(),
            current?.Version ?? 0,
            NutritionTargetScheduleDraft.Create(NutritionTargetPlacement.Place(current?.Versions ?? [], version)),
            cancellationToken);
        return Targets(saved);
    }

    private static NutritionTargetsResult Targets(NutritionTargetScheduleSnapshot schedule) =>
        new(schedule.Versions.OrderBy(item => item.EffectiveFrom).Select(GainerNutritionTools.Target).ToList());

    /// <summary>The first day of a new target: today up to 7 days ahead, default today.</summary>
    private DateOnly TargetStart(DateOnly? effectiveFrom)
    {
        DateOnly today = McpDates.Today(timeProvider);
        DateOnly from = effectiveFrom ?? today;
        return from >= today && from <= today.AddDays(McpWrites.MaximumDaysAhead)
            ? from
            : throw new McpException($"effectiveFrom must lie between today and {McpWrites.MaximumDaysAhead} days ahead.");
    }

    /// <summary>The rest-day target needs all four values or none.</summary>
    private static NutritionMacroTargets? RestTargets(decimal? kcal, decimal? protein, decimal? carbs, decimal? fat) =>
        (kcal, protein, carbs, fat) switch
        {
            (null, null, null, null) => null,
            ({ } k, { } p, { } c, { } f) => new NutritionMacroTargets(k, p, c, f),
            _ => throw new McpException("Give all four rest-day values or none."),
        };

    /// <summary>
    /// Older apps would show and save the target without an adjustment the user switches on, and drop the derivation
    /// of a calculated target that stays.
    /// </summary>
    private static int TargetProtocol(TargetRequest target, bool keepsCalculated) =>
        (target.ActivityAdjustment, keepsCalculated) switch
        {
            (true, _) => SyncResourceProtocol.ProtocolSixteen,
            (false, true) => SyncResourceProtocol.ProtocolEight,
            _ => SyncResourceProtocol.ProtocolSix,
        };

    private static string TargetQuestion(
        TargetRequest target,
        NutritionTargetScheduleSnapshot? schedule,
        DateOnly today,
        NutritionTargetVersionDraft? running,
        bool keepsCalculated)
    {
        string restText = target.Rest is { } rest ? $"; Ruhetag {MacroText(rest)}" : string.Empty;
        string keptText = keepsCalculated ? " Das berechnete Ziel bleibt berechnet." : string.Empty;
        string replaced = NutritionTargetWrites.ReplacedText(
            schedule, target.From, today, "Das bisherige Ziel endet am Vortag.");
        return $"Ernährungsziel ab {McpWrites.Date(target.From)}: {MacroText(target.Macros)}{restText}." +
            $"{ActivityText(target.ActivityAdjustment, running?.ActivityAdjustment ?? false)}{keptText}{replaced} " +
            "Übernehmen?";
    }

    /// <summary>Names the switch when it is on or when the new target turns off a running adjustment.</summary>
    private static string ActivityText(bool requested, bool running) => (requested, running) switch
    {
        (true, _) => " Aktivitätsausgleich an.",
        (false, true) => " Aktivitätsausgleich aus.",
        _ => string.Empty,
    };

    private static string MacroText(NutritionMacroTargets macros) =>
        $"{McpWrites.Number(macros.Kilocalories)} kcal, Eiweiß {McpWrites.Number(macros.ProteinGrams)} g, " +
        $"Kohlenhydrate {McpWrites.Number(macros.CarbohydrateGrams)} g, Fett {McpWrites.Number(macros.FatGrams)} g";

    private static NutritionTargetVersionDraft NewVersion(TargetRequest target)
    {
        NutritionTargetVersionDraft version = NutritionTargetVersionDraft.CreateInGrams(
            new NutritionTargetPhase(Guid.NewGuid(), target.Name, target.Category, target.From),
            target.Macros,
            new NutritionTargetOptions(SaltGrams: target.Salt, FiberGrams: target.Fiber))
            with
        {
            ActivityAdjustment = target.ActivityAdjustment,
        };
        return target.Rest is { } rest
            ? version with { RestDay = NutritionRestDayTargetDraft.Create(NutritionTargetInputMode.Grams, rest) }
            : version;
    }

    /// <summary>A requested target; its text form binds the confirmation.</summary>
    private sealed record TargetRequest(
        DateOnly From,
        NutritionMacroTargets Macros,
        NutritionMacroTargets? Rest,
        decimal? Fiber,
        decimal? Salt,
        string Name,
        NutritionGoalCategory Category,
        bool ActivityAdjustment);

    private async Task<IReadOnlyList<FoodAmount>?> ComponentsAsync(
        IReadOnlyList<SavedMealComponentInput>? components,
        DateOnly? fromDate,
        MealType? fromMeal,
        CancellationToken cancellationToken)
    {
        if (components is not null && fromDate is not null)
        {
            throw new McpException("Give components or fromDate, not both.");
        }

        if (fromDate is { } date)
        {
            MealType meal = fromMeal ?? throw new McpException("fromMeal is required with fromDate.");
            NutritionDaySnapshot day = await nutrition.GetDayAsync(McpWrites.Day(timeProvider, date), cancellationToken)
                ?? throw new McpException("Nothing is logged on fromDate.");
            List<FoodAmount> items = day.Entries.Where(entry => entry.Meal == meal).OrderBy(entry => entry.Position)
                .Select(GainerNutritionWriteTools.Amount).ToList();
            return items.Count > 0 ? items : throw new McpException("This meal has no entries on fromDate.");
        }

        if (components is null)
        {
            return null;
        }

        var resolved = new List<FoodAmount>();
        foreach (SavedMealComponentInput component in components)
        {
            resolved.Add(await foods.ResolveAsync(component.Food(), component.Grams, component.Pieces, null, cancellationToken));
        }

        return resolved;
    }

    private static NutritionDayKind? ParseKind(string value) => value switch
    {
        "Training" => NutritionDayKind.Training,
        "Rest" => NutritionDayKind.Rest,
        "None" => null,
        _ => throw new McpException("dayKind must be Training, Rest or None."),
    };

    private static string KindText(NutritionDayKind? kind) => kind switch
    {
        NutritionDayKind.Training => "Trainingstag",
        NutritionDayKind.Rest => "Ruhetag",
        _ => "keine",
    };

    /// <summary>Everything of a component that is saved, except the retrieval time of its source.</summary>
    private static string Describe(FoodAmount item) => string.Join(
        ',',
        item.Name,
        item.Brand,
        item.Grams.ToString(CultureInfo.InvariantCulture),
        item.Per100Grams,
        item.Source?.Provider,
        item.Source?.Barcode,
        item.Source?.BasisGrams.ToString(CultureInfo.InvariantCulture),
        item.Portion);

    private static SavedMealResult Meal(ReusableMealSnapshot meal) => new(
        meal.ReusableMealId,
        meal.Name,
        meal.Description,
        meal.StandardPortion,
        meal.Status == ReusableMealStatus.Archived,
        meal.Components.OrderBy(component => component.Position)
            .Select(component => new SavedMealComponentResult(component.Name, component.Brand, component.AmountGrams, component.Totals))
            .ToList(),
        meal.PreparationNotes);

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}

/// <summary>A component of a saved meal: one food source as in log_food and its amount.</summary>
public sealed record SavedMealComponentInput(
    [property: Description("Barcode of a catalog product.")] string? Barcode = null,
    [property: Description("Entry ID from list_recent_foods.")] Guid? RecentEntryId = null,
    [property: Description("Name of a food with stated values.")] string? Name = null,
    [property: Description("Brand of a food with stated values.")] string? Brand = null,
    [property: Description("kcal per 100 g, with name.")] decimal? KcalPer100g = null,
    [property: Description("Protein in g per 100 g, with name.")] decimal? ProteinPer100g = null,
    [property: Description("Carbohydrates in g per 100 g, with name.")] decimal? CarbsPer100g = null,
    [property: Description("Fat in g per 100 g, with name.")] decimal? FatPer100g = null,
    [property: Description("Fiber in g per 100 g, with name.")] decimal? FiberPer100g = null,
    [property: Description("Salt in g per 100 g, with name.")] decimal? SaltPer100g = null,
    [property: Description("Amount in grams.")] decimal? Grams = null,
    [property: Description("Amount in pieces.")] decimal? Pieces = null)
{
    [Description("Caffeine in mg per 100 g, with name.")]
    public decimal? CaffeineMilligramsPer100Grams { get; init; }

    [Description("ID of an active saved food from list_saved_foods; the component is a snapshot of it.")]
    public Guid? SavedFoodId { get; init; }

    public FoodInput Food() => new(
        Barcode, RecentEntryId, Name, Brand, KcalPer100g, ProteinPer100g, CarbsPer100g, FatPer100g, FiberPer100g, SaltPer100g)
    {
        CaffeineMilligramsPer100Grams = CaffeineMilligramsPer100Grams,
        SavedFoodId = SavedFoodId,
    };
}
