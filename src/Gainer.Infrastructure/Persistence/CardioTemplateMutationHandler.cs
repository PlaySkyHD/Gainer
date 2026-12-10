using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Saves a cardio interval template as a complete state and deletes it by removing the row, like a day template.
/// Sessions recorded with a template hold copies of its name and phases and stay unchanged.
/// </summary>
public sealed class CardioTemplateMutationHandler(
    AppDbContext context,
    IUserContext userContext,
    TimeProvider timeProvider,
    IChangeCollector? changeCollector = null) : ICardioTemplateMutationHandler
{
    public async Task<CardioTemplateSnapshot> SaveAsync(
        SaveCardioTemplateMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = CurrentUserId();
        CardioTemplate? template = await context.CardioTemplates
            .SingleOrDefaultAsync(item => item.Id == mutation.TemplateId, cancellationToken);
        DateTime utcNow = timeProvider.GetUtcNow().UtcDateTime;
        if (template is null)
        {
            if (mutation.BaseVersion != 0) throw new CardioTemplateNotFoundException();
            if (await context.CardioTemplates.CountAsync(cancellationToken) >= CardioTemplateLimits.MaxTemplates)
            {
                throw new CardioTemplateValidationException(new Dictionary<string, string>
                {
                    ["templates"] = $"A user can have at most {CardioTemplateLimits.MaxTemplates} own cardio templates.",
                });
            }

            template = new CardioTemplate
            {
                Id = mutation.TemplateId,
                CreatedAtUtc = utcNow,
                UpdatedAtUtc = utcNow,
                Version = 1,
            };
            context.CardioTemplates.Add(template);
        }
        else
        {
            if (template.Version != mutation.BaseVersion)
                throw new CardioTemplateConflictException("The cardio template changed since the supplied base version.");
            template.UpdatedAtUtc = utcNow;
            template.Version++;
        }

        template.Name = mutation.Draft.Name;
        template.Phases = mutation.Draft.Phases;
        await SaveOrConflictAsync(cancellationToken);

        CardioTemplateSnapshot snapshot = Snapshot(template);
        changeCollector?.CaptureUpsert(snapshot);
        return snapshot;
    }

    public async Task<long> DeleteAsync(
        DeleteCardioTemplateMutation mutation,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(mutation);
        _ = CurrentUserId();
        CardioTemplate template = await context.CardioTemplates
            .SingleOrDefaultAsync(item => item.Id == mutation.TemplateId, cancellationToken)
            ?? throw new CardioTemplateNotFoundException();
        if (template.Version != mutation.BaseVersion)
            throw new CardioTemplateConflictException("The cardio template changed since the supplied base version.");

        long deletedVersion = template.Version + 1;
        context.CardioTemplates.Remove(template);
        await SaveOrConflictAsync(cancellationToken);
        changeCollector?.CaptureDeletion(ResourceKey.Create(ResourceKind.CardioTemplate, template.Id), deletedVersion);
        return deletedVersion;
    }

    internal static CardioTemplateSnapshot Snapshot(CardioTemplate template) => new(
        template.Id,
        template.Name,
        template.Phases,
        template.CreatedAtUtc,
        template.UpdatedAtUtc,
        template.Version);

    private async Task SaveOrConflictAsync(CancellationToken cancellationToken)
    {
        try { await context.SaveChangesAsync(cancellationToken); }
        catch (DbUpdateConcurrencyException)
        {
            throw new CardioTemplateConflictException("The cardio template changed concurrently.");
        }
        // The lookup already found no own template with this id, so a key violation on insert means the id belongs to
        // another user. No pull heals that; the sync processor reports it as a permanent invalid payload.
    }

    private Guid CurrentUserId() =>
        userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
}
