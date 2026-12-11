using System.ComponentModel;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The cardio interval templates the app offers when starting a guided session.</summary>
[McpServerToolType]
public sealed class GainerCardioTemplateTools(ICardioTemplateQueries templates, IUserProfileQueries profiles)
{
    [McpServerTool(Name = "list_cardio_templates", Title = "Intervall-Vorlagen", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The user's cardio interval templates as the app lists them: the built-in templates first " +
        "(builtIn true, fixed templateId, no version; they cannot be changed or deleted), then the own templates " +
        "oldest first with templateId and version. Each template has totalSeconds, needsZones and its phases in " +
        "order with name, durationSeconds and target: None, Zone with zone (1-5) or Bpm with lowBpm and highBpm. Zone " +
        "targets stay zone numbers: the phone turns them into heart rates from the maximum heart rate (or the age) " +
        "and the resting heart rate in get_profile when a session starts; with zonesAvailable false the app cannot " +
        "start a template with zones until the user sets the maximum heart rate or birth date. ownCount and maxOwn " +
        "give the number of own templates and the limit.")]
    public async Task<CardioTemplateListResult> ListCardioTemplates(CancellationToken cancellationToken = default)
    {
        IReadOnlyList<CardioTemplateSnapshot> own = await templates.ListAsync(cancellationToken);
        UserProfileSnapshot? profile = await profiles.GetAsync(cancellationToken);
        List<CardioTemplateResult> results =
        [
            .. CardioTemplateBuiltIns.All.Select(template =>
                CardioTemplateResult.BuiltInTemplate(template.Id, template.Name, template.Phases)),
            .. own.Select(CardioTemplateResult.Own),
        ];
        bool zonesAvailable = profile?.Values.MaxHeartRateBpm is not null || profile?.Values.BirthDate is not null;
        return new CardioTemplateListResult(results, own.Count, CardioTemplateLimits.MaxTemplates, zonesAvailable);
    }
}
