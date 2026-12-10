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

/// <summary>
/// Logs and changes entries of nutrition days for connected assistants with write permission. Every write goes through
/// <see cref="IConnectorWriter" /> and reaches the phone as a foreign change, which the app merges into its own
/// waiting changes.
/// </summary>
[McpServerToolType]
public sealed class GainerNutritionWriteTools(
    IConnectorWriter writer,
    INutritionQueries nutrition,
    ISmartNutritionQueries smartNutrition,
    INutritionDayTemplateQueries templates,
    FoodSources foods,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext,
    TimeProvider timeProvider)
{
    private const string WriteHint = " Only on the user's explicit request; summarise what you log before calling.";

    [McpServerTool(Name = "log_food", Title = "Essen eintragen", ReadOnly = false, Destructive = false, Idempotent = false,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Adds food to a meal of a local day (default today), behind the entries already there, like adding it " +
        "in the app. Give exactly one source: barcode (from search_foods or get_food_by_barcode), savedMealId (from " +
        "list_saved_meals; logs every component, scaled by portions, default the meal's standard portion), " +
        "savedFoodId (from list_saved_foods or get_food_by_barcode; logs a snapshot of the saved food, pieces count its " +
        "first portion, without an amount its defaultAmount), " +
        "recentEntryId (from list_recent_foods), or name with kcalPer100g and optionally macros per 100 g when the " +
        "user states the values or no product fits (caffeineMilligramsPer100Grams: caffeine in mg per 100 g, only " +
        "when known). Amount in grams or pieces; without an amount a recent food takes " +
        "its habitual portion in this meal (byMeal of list_recent_foods, otherwise its last portion; a portion in " +
        "pieces is logged as pieces of the newest piece weight) and a product its serving size. Without time an entry " +
        "for today gets the current local time, other days the meal's usual time (Breakfast 08:00, Lunch 12:00, " +
        "Dinner 19:00, Snacks 15:00). A repeated identical call within 2 minutes returns " +
        "the first result marked AlreadyDone; pass again=true only when the user wants the same food twice." + WriteHint)]
    public async Task<WriteResult<NutritionDayWriteResult>> LogFood(
        RequestContext<CallToolRequestParams> request,
        [Description("Meal: Breakfast, Lunch, Dinner or Snacks.")] MealType meal,
        [Description("Local day (YYYY-MM-DD), default today; 30 days back to 7 days ahead.")] DateOnly? date = null,
        [Description("Barcode of a catalog product.")] string? barcode = null,
        [Description("ID of a saved meal.")] Guid? savedMealId = null,
        [Description("Entry ID from list_recent_foods.")] Guid? recentEntryId = null,
        [Description("ID of an active saved food from list_saved_foods.")] Guid? savedFoodId = null,
        [Description("Name of a food with stated values.")] string? name = null,
        [Description("Brand of a food with stated values.")] string? brand = null,
        [Description("kcal per 100 g, with name.")] decimal? kcalPer100g = null,
        [Description("Protein in g per 100 g, with name.")] decimal? proteinPer100g = null,
        [Description("Carbohydrates in g per 100 g, with name.")] decimal? carbsPer100g = null,
        [Description("Fat in g per 100 g, with name.")] decimal? fatPer100g = null,
        [Description("Fiber in g per 100 g, with name.")] decimal? fiberPer100g = null,
        [Description("Salt in g per 100 g, with name.")] decimal? saltPer100g = null,
        [Description("Caffeine in mg per 100 g, with name.")] decimal? caffeineMilligramsPer100Grams = null,
        [Description("Amount in grams.")] decimal? grams = null,
        [Description("Amount in pieces, for foods with a piece weight.")] decimal? pieces = null,
        [Description("Portions of a saved meal, 0.01 to 100.")] decimal? portions = null,
        [Description("Local time eaten (HH:mm); default now for today, else the meal's usual time.")] string? time = null,
        [Description("True to log the same again although an identical call was saved less than 2 minutes ago (the user really wants it twice).")] bool again = false,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = McpWrites.Day(timeProvider, date);
        TimeOnly localTime = EntryTime(day, meal, time);
        var food = new FoodInput(barcode, recentEntryId, name, brand, kcalPer100g, proteinPer100g, carbsPer100g,
            fatPer100g, fiberPer100g, saltPer100g)
        {
            CaffeineMilligramsPer100Grams = caffeineMilligramsPer100Grams,
            SavedFoodId = savedFoodId,
        };
        if (savedMealId is not null &&
            (barcode is not null || recentEntryId is not null || name is not null || savedFoodId is not null))
        {
            throw new McpException("Give exactly one food source.");
        }

        // The catalog is asked before the write: no network call while the sync state is locked.
        IReadOnlyList<FoodAmount> items = savedMealId is { } mealId
            ? await SavedMealAsync(mealId, portions, cancellationToken)
            : [await foods.ResolveAsync(food, grams, pieces, meal, cancellationToken)];
        string arguments = string.Join('|', Iso(day), meal, time, savedMealId, Invariant(portions), FoodSources.Describe(food, grams, pieces));
        // A snapshot of a saved food needs a writer that knows saved foods, as every write of them.
        int protocol = savedFoodId is null ? SyncResourceProtocol.ProtocolSix : SyncResourceProtocol.ProtocolThirteen;
        return await deduplicator.RunOnceAsync(request.User, "log_food", arguments, again, () => McpWrites.RunAsync(() =>
            writer.WriteAsync(protocol, async (session, token) =>
            {
                NutritionDaySnapshot? current = await nutrition.GetDayAsync(day, token);
                List<NutritionEntryInput> entries = Inputs(current);
                int position = NextPosition(entries, meal);
                var added = new List<Guid>();
                foreach (FoodAmount item in items)
                {
                    Guid entryId = Guid.NewGuid();
                    added.Add(entryId);
                    entries.Add(Input(entryId, meal, position++, item, localTime));
                }

                NutritionDaySnapshot saved = await SaveAsync(session, day, current, entries, current?.DayKind, token);
                string what = items.Count == 1
                    ? $"{items[0].Name} ({McpWrites.Number(items[0].Grams)} g)"
                    : $"{items.Count} Einträge";
                return Done($"{what} zu {Meal(meal)} am {McpWrites.Date(day)} eingetragen.", saved, added);
            }, cancellationToken)), cancellationToken);
    }

    [McpServerTool(Name = "update_nutrition_entry", Title = "Eintrag ändern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Changes the amount (grams or pieces), the meal, the local time or the caffeine per 100 g of one logged entry. Entry IDs come from " +
        "get_nutrition_days. Needs the user's confirmation: the first call changes nothing and returns a summary and a " +
        "confirmationToken (unless the client asks the user itself); show the summary, and only after the user agrees " +
        "call again with the same arguments and the token. The token is valid for 5 minutes and only for this change." +
        WriteHint)]
    public async Task<WriteResult<NutritionDayWriteResult>> UpdateNutritionEntry(
        RequestContext<CallToolRequestParams> request,
        [Description("Local day of the entry (YYYY-MM-DD).")] DateOnly date,
        [Description("ID of the entry.")] Guid entryId,
        [Description("New amount in grams.")] decimal? grams = null,
        [Description("New amount in pieces, for entries with a piece weight.")] decimal? pieces = null,
        [Description("New meal: Breakfast, Lunch, Dinner or Snacks.")] MealType? meal = null,
        [Description("New local time eaten (HH:mm); the meal stays unless given.")] string? time = null,
        [Description("Caffeine in mg per 100 g, for an entry that lacks it or has a wrong value.")] decimal? caffeineMilligramsPer100Grams = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = McpWrites.Day(timeProvider, date);
        if (grams is null && pieces is null && meal is null && time is null && caffeineMilligramsPer100Grams is null)
        {
            throw new McpException("Give grams, pieces, meal, time or caffeineMilligramsPer100Grams to change.");
        }

        TimeOnly? newTime = time is null ? null : ParseTime(time);

        (NutritionDaySnapshot current, NutritionEntrySnapshot entry) = await EntryAsync(day, entryId, cancellationToken);
        NutritionPer100Grams per100 = entry.Per100Grams with
        {
            CaffeineMilligrams = caffeineMilligramsPer100Grams ?? entry.Per100Grams.CaffeineMilligrams,
        };
        FoodAmount amount = grams is null && pieces is null
            ? new FoodAmount(entry.ProductName, entry.Brand, entry.AmountGrams, per100, entry.Source, entry.Portion)
            : FoodSources.Amount(entry.ProductName, entry.Brand, per100, entry.Source, entry.Portion?.PieceGrams, grams, pieces);
        MealType target = meal ?? entry.Meal;
        TimeOnly targetTime = newTime ?? entry.LocalTime ?? NutritionMealTimes.Default(target);
        string question = $"„{entry.ProductName}“ am {McpWrites.Date(day)} ändern: {McpWrites.Number(entry.AmountGrams)} g " +
            $"{Meal(entry.Meal)} {Clock(entry.LocalTime)}{Caffeine(entry.Per100Grams)} → {McpWrites.Number(amount.Grams)} g " +
            $"{Meal(target)} {Clock(targetTime)}{Caffeine(per100)}?";
        string operation = string.Join('|', Iso(day), entryId, current.Version, Invariant(amount.Grams),
            Invariant(amount.Portion?.PieceCount), target, NutritionMealTimes.Format(targetTime), Invariant(per100.CaffeineMilligrams));
        if (confirmations.Check<NutritionDayWriteResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            NutritionDaySnapshot day2 = await CurrentAsync(day, current.Version, token);
            List<NutritionEntryInput> entries = Inputs(day2).Where(item => item.EntryId != entryId).ToList();
            int position = target == entry.Meal ? entry.Position : NextPosition(entries, target);
            entries.Add(Input(entryId, target, position, amount, targetTime));
            NutritionDaySnapshot saved = await SaveAsync(session, day, day2, entries, day2.DayKind, token);
            return Done($"„{entry.ProductName}“ am {McpWrites.Date(day)} geändert.", saved, [entryId]);
        }, cancellationToken));
    }

    [McpServerTool(Name = "delete_nutrition_entry", Title = "Eintrag löschen", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Deletes one logged entry of a day. Entry IDs come from get_nutrition_days. Needs the user's " +
        "confirmation: the first call deletes nothing and returns a summary and a confirmationToken (unless the client " +
        "asks the user itself); show the summary, and only after the user agrees call again with the same arguments " +
        "and the token." + WriteHint)]
    public async Task<WriteResult<NutritionDayWriteResult>> DeleteNutritionEntry(
        RequestContext<CallToolRequestParams> request,
        [Description("Local day of the entry (YYYY-MM-DD).")] DateOnly date,
        [Description("ID of the entry.")] Guid entryId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = McpWrites.Day(timeProvider, date);
        (NutritionDaySnapshot current, NutritionEntrySnapshot entry) = await EntryAsync(day, entryId, cancellationToken);
        string question = $"„{entry.ProductName}“ ({McpWrites.Number(entry.AmountGrams)} g, {Meal(entry.Meal)}) vom " +
            $"{McpWrites.Date(day)} löschen?";
        string operation = string.Join('|', Iso(day), entryId, current.Version);
        if (confirmations.Check<NutritionDayWriteResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            NutritionDaySnapshot day2 = await CurrentAsync(day, current.Version, token);
            List<NutritionEntryInput> entries = Inputs(day2).Where(item => item.EntryId != entryId).ToList();
            NutritionDaySnapshot saved = await SaveAsync(session, day, day2, entries, day2.DayKind, token);
            return Done($"„{entry.ProductName}“ vom {McpWrites.Date(day)} gelöscht.", saved, []);
        }, cancellationToken));
    }

    [McpServerTool(Name = "set_day_kind", Title = "Tagesart festlegen", ReadOnly = false, Destructive = true,
        Idempotent = true, OpenWorld = false, UseStructuredContent = true)]
    [Description("Sets whether a local day counts as Training or Rest day for its nutrition target, or Automatic to " +
        "let the training schedule decide, like the day type switch in the app. Replacing a type the user chose " +
        "needs the user's confirmation (summary and confirmationToken first, as with update_nutrition_entry)." + WriteHint)]
    public async Task<WriteResult<NutritionDayWriteResult>> SetDayKind(
        RequestContext<CallToolRequestParams> request,
        [Description("Training, Rest or Automatic.")] string dayKind,
        [Description("Local day (YYYY-MM-DD), default today.")] DateOnly? date = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = McpWrites.Day(timeProvider, date);
        NutritionDayKind? kind = dayKind switch
        {
            "Training" => NutritionDayKind.Training,
            "Rest" => NutritionDayKind.Rest,
            "Automatic" => null,
            _ => throw new McpException("dayKind must be Training, Rest or Automatic."),
        };
        NutritionDaySnapshot? current = await nutrition.GetDayAsync(day, cancellationToken);
        if (current?.DayKind == kind)
        {
            return new WriteResult<NutritionDayWriteResult>(WriteStatus.Unchanged, "Die Tagesart war schon so festgelegt.");
        }

        if (current?.DayKind is { } chosen)
        {
            string question = $"Tagesart am {McpWrites.Date(day)} von {Kind(chosen)} auf {Kind(kind)} ändern?";
            string operation = string.Join('|', Iso(day), current.Version, kind);
            if (confirmations.Check<NutritionDayWriteResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
            {
                return pending;
            }
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            NutritionDaySnapshot? day2 = await nutrition.GetDayAsync(day, token);
            if (day2?.Version != current?.Version)
            {
                throw new McpException("The day changed in the meantime; call again.");
            }

            NutritionDaySnapshot saved = await SaveAsync(session, day, day2, Inputs(day2), kind, token);
            return Done($"Tagesart am {McpWrites.Date(day)}: {Kind(kind)}.", saved, []);
        }, cancellationToken));
    }

    [McpServerTool(Name = "apply_day_template", Title = "Tagesvorlage anwenden", ReadOnly = false, Destructive = false,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Adds all entries of a nutrition day template (IDs from list_day_templates) to a local day, each meal " +
        "behind the entries already there; nothing is replaced. A repeated identical call within 2 minutes returns " +
        "the first result marked AlreadyDone; pass again=true only when the user wants it twice." + WriteHint)]
    public async Task<WriteResult<NutritionDayWriteResult>> ApplyDayTemplate(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the day template.")] Guid templateId,
        [Description("Local day (YYYY-MM-DD), default today.")] DateOnly? date = null,
        [Description("True to log the same again although an identical call was saved less than 2 minutes ago (the user really wants it twice).")] bool again = false,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = McpWrites.Day(timeProvider, date);
        return await deduplicator.RunOnceAsync(request.User, "apply_day_template", $"{templateId}|{Iso(day)}", again, () =>
            McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
            {
                NutritionDayTemplateSnapshot template = (await templates.ListAsync(token))
                    .FirstOrDefault(item => item.TemplateId == templateId)
                    ?? throw new McpException("No day template with this ID.");
                NutritionDaySnapshot? current = await nutrition.GetDayAsync(day, token);
                List<NutritionEntryInput> entries = Inputs(current);
                var added = new List<Guid>();
                foreach (MealType meal in Enum.GetValues<MealType>())
                {
                    int position = NextPosition(entries, meal);
                    foreach (NutritionEntrySnapshot entry in template.Entries.Where(item => item.Meal == meal).OrderBy(item => item.Position))
                    {
                        Guid entryId = Guid.NewGuid();
                        added.Add(entryId);
                        entries.Add(Input(entryId, meal, position++, Amount(entry), NutritionMealTimes.Default(meal)));
                    }
                }

                NutritionDaySnapshot saved = await SaveAsync(session, day, current, entries, current?.DayKind, token);
                return Done($"Vorlage „{template.Name}“ am {McpWrites.Date(day)} eingetragen ({added.Count} Einträge).", saved, added);
            }, cancellationToken)), cancellationToken);
    }

    /// <summary>Entries of a saved meal scaled like the app: piece counts scale and give the grams, otherwise grams scale.</summary>
    private async Task<IReadOnlyList<FoodAmount>> SavedMealAsync(Guid mealId, decimal? portions, CancellationToken cancellationToken)
    {
        ReusableMealSnapshot meal = await smartNutrition.GetReusableMealAsync(mealId, cancellationToken)
            ?? throw new McpException("No saved meal with this ID.");
        if (meal.Status != ReusableMealStatus.Active)
        {
            throw new McpException("This saved meal is archived.");
        }

        decimal scale = portions ?? meal.StandardPortion;
        if (scale is < 0.01m or > 100m)
        {
            throw new McpException("portions must be between 0.01 and 100.");
        }

        return meal.Components.OrderBy(item => item.Position).Select(component =>
        {
            decimal? pieceCount = component.Portion?.PieceCount is { } count ? Round(count * scale) : null;
            NutritionPortion? portion = component.Portion is { } piece ? new NutritionPortion(piece.PieceGrams, pieceCount) : null;
            decimal grams = portion?.AmountGrams ?? Round(component.AmountGrams * scale);
            return new FoodAmount(component.Name, component.Brand, grams, component.Per100Grams, component.Source, portion);
        }).ToList();
    }

    private async Task<(NutritionDaySnapshot Day, NutritionEntrySnapshot Entry)> EntryAsync(
        DateOnly day,
        Guid entryId,
        CancellationToken cancellationToken)
    {
        NutritionDaySnapshot current = await nutrition.GetDayAsync(day, cancellationToken)
            ?? throw new McpException("Nothing is logged on this day.");
        NutritionEntrySnapshot entry = current.Entries.FirstOrDefault(item => item.EntryId == entryId)
            ?? throw new McpException("No entry with this ID on this day; call get_nutrition_days for current IDs.");
        return (current, entry);
    }

    /// <summary>The day inside the write; a version other than the confirmed one needs a new confirmation.</summary>
    private async Task<NutritionDaySnapshot> CurrentAsync(DateOnly day, long confirmedVersion, CancellationToken cancellationToken)
    {
        NutritionDaySnapshot? current = await nutrition.GetDayAsync(day, cancellationToken);
        return current is not null && current.Version == confirmedVersion
            ? current
            : throw new McpException("The day changed since the confirmation; call again without the token for a new summary.");
    }

    internal static Task<NutritionDaySnapshot> SaveAsync(
        IConnectorWriteSession session,
        DateOnly day,
        NutritionDaySnapshot? current,
        IReadOnlyList<NutritionEntryInput> entries,
        NutritionDayKind? dayKind,
        CancellationToken cancellationToken) =>
        session.SaveNutritionDayAsync(
            current?.NutritionDayId ?? Guid.NewGuid(), day, current?.Version ?? 0, entries, dayKind, cancellationToken);

    internal static List<NutritionEntryInput> Inputs(NutritionDaySnapshot? day) =>
        (day?.Entries ?? []).Select(entry => Input(entry.EntryId, entry.Meal, entry.Position, Amount(entry), entry.LocalTime)).ToList();

    internal static FoodAmount Amount(NutritionEntrySnapshot entry) =>
        new(entry.ProductName, entry.Brand, entry.AmountGrams, entry.Per100Grams, entry.Source, entry.Portion);

    internal static NutritionEntryInput Input(Guid entryId, MealType meal, int position, FoodAmount item, TimeOnly? localTime = null) =>
        NutritionEntryInput.Create(entryId, meal, position, item.Name, item.Grams, item.Per100Grams,
            new NutritionItemDetails(item.Brand, item.Source, item.Portion)).WithLocalTime(localTime);

    /// <summary>The given time, else now for today and the meal's usual time for other days, as in the app.</summary>
    private TimeOnly EntryTime(DateOnly day, MealType meal, string? time)
    {
        if (time is not null) return ParseTime(time);
        return day == McpDates.Today(timeProvider) ? McpDates.Now(timeProvider) : NutritionMealTimes.Default(meal);
    }

    private static TimeOnly ParseTime(string time) =>
        NutritionMealTimes.Parse(time) ?? throw new McpException("time must be a local time like 07:45.");

    private static string Caffeine(NutritionPer100Grams per100) => per100.CaffeineMilligrams is { } caffeine
        ? $", {McpWrites.Number(caffeine)} mg Koffein pro 100 g"
        : string.Empty;

    private static string Clock(TimeOnly? time) => time is { } value ? $"{NutritionMealTimes.Format(value)} Uhr" : string.Empty;

    internal static int NextPosition(IEnumerable<NutritionEntryInput> entries, MealType meal) =>
        entries.Where(item => item.Meal == meal).Select(item => item.Position + 1).DefaultIfEmpty(0).Max();

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");

    private static WriteResult<NutritionDayWriteResult> Done(string summary, NutritionDaySnapshot day, IReadOnlyList<Guid> changed) =>
        new(WriteStatus.Done, summary, Result: new NutritionDayWriteResult(
            day.LocalDate,
            day.DayKind,
            day.Totals,
            day.Entries.OrderBy(item => item.Meal).ThenBy(item => item.Position).Select(GainerNutritionTools.Entry).ToList(),
            changed));

    private static decimal Round(decimal value) => decimal.Round(value, 2, MidpointRounding.AwayFromZero);

    private static string Iso(DateOnly day) => day.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    private static string Invariant(decimal? value) => value?.ToString(CultureInfo.InvariantCulture) ?? string.Empty;

    internal static string Meal(MealType meal) => meal switch
    {
        MealType.Breakfast => "Frühstück",
        MealType.Lunch => "Mittagessen",
        MealType.Dinner => "Abendessen",
        _ => "Snacks",
    };

    private static string Kind(NutritionDayKind? kind) => kind switch
    {
        NutritionDayKind.Training => "Trainingstag",
        NutritionDayKind.Rest => "Ruhetag",
        _ => "automatisch",
    };
}

/// <summary>The nutrition day after a write, with the IDs of the entries the write added or changed.</summary>
public sealed record NutritionDayWriteResult(
    DateOnly Date,
    NutritionDayKind? DayKind,
    NutritionTotals Totals,
    IReadOnlyList<NutritionEntryResult> Entries,
    IReadOnlyList<Guid> ChangedEntryIds);
