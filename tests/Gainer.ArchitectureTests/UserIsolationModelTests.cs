using System.Linq.Expressions;
using System.Reflection;
using Gainer.Core.Security;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata;

namespace Gainer.ArchitectureTests;

/// <summary>The EF model isolates every user-owned entity by its owner; building the model needs no database.</summary>
[TestClass]
public sealed class UserIsolationModelTests
{
    [TestMethod]
    public void UserIdOfUserOwnedEntitiesHasOnlyAPrivateSetter()
    {
        // EF Core maps only properties with a setter by convention; without it isolation depends on each mapping.
        MethodInfo? setter = typeof(UserOwnedEntity).GetProperty(nameof(UserOwnedEntity.UserId))?.SetMethod;

        Assert.IsNotNull(setter, "UserOwnedEntity.UserId needs a setter so that EF Core maps it.");
        Assert.IsTrue(setter.IsPrivate, "UserOwnedEntity.UserId must keep a private setter.");
    }

    // Sign-in and account management read these before a user context exists (refresh token, invitation token,
    // Identity); they hold no fitness data (security.instructions.md).
    private static readonly string[] AccountEntities =
    [
        "AccountInvitation",
        "DeviceSession",
        "IdentityUserClaim<Guid>",
        "IdentityUserLogin<Guid>",
        "IdentityUserPasskey<Guid>",
        "IdentityUserRole<Guid>",
        "IdentityUserToken<Guid>",
    ];

    [TestMethod]
    public void EveryEntityWithAUserIdIsUserOwnedOrAnAccountEntity()
    {
        using AppDbContext context = CreateContext();

        string[] unowned = context.Model.GetEntityTypes()
            .Where(entity => entity.FindProperty(nameof(IUserOwnedEntity.UserId)) is not null
                && !typeof(IUserOwnedEntity).IsAssignableFrom(entity.ClrType))
            .Select(entity => entity.DisplayName())
            .ToArray();

        string[] notOwned = [.. unowned.Except(AccountEntities, StringComparer.Ordinal)];
        Assert.IsEmpty(notOwned, $"Implement {nameof(IUserOwnedEntity)} for: {string.Join(", ", notOwned)}.");
        string[] stale = [.. AccountEntities.Except(unowned, StringComparer.Ordinal)];
        Assert.IsEmpty(stale, $"Remove from {nameof(AccountEntities)}: {string.Join(", ", stale)}.");
    }

    [TestMethod]
    public void EveryUserOwnedEntityIsMappedWithItsOwnerAndFilteredByTheCurrentUser()
    {
        using AppDbContext context = CreateContext();

        IEntityType[] owned = context.Model.GetEntityTypes()
            .Where(entity => typeof(IUserOwnedEntity).IsAssignableFrom(entity.ClrType))
            .ToArray();
        Assert.IsNotEmpty(owned);

        List<string> violations = [];
        foreach (IEntityType entity in owned)
        {
            if (entity.FindProperty(nameof(IUserOwnedEntity.UserId)) is null)
            {
                violations.Add($"{entity.ClrType.Name} does not map {nameof(IUserOwnedEntity.UserId)}.");
            }

            // Query filters live on the root of an inheritance hierarchy.
            if (!entity.GetRootType().GetDeclaredQueryFilters().Any(filter => FiltersByOwner(filter.Expression)))
            {
                violations.Add($"{entity.ClrType.Name} has no query filter on {nameof(IUserOwnedEntity.UserId)}.");
            }
        }

        Assert.IsEmpty(violations, string.Join(Environment.NewLine, violations));
    }

    private static AppDbContext CreateContext() =>
        new(new DbContextOptionsBuilder<AppDbContext>().UseNpgsql("Host=localhost;Database=architecture_tests").Options, new NoUser());

    private static bool FiltersByOwner(LambdaExpression? filter) =>
        filter is not null && new OwnerAccessFinder(filter.Parameters[0]).Finds(filter.Body);

    private sealed class OwnerAccessFinder(ParameterExpression entity) : ExpressionVisitor
    {
        private bool found;

        public bool Finds(Expression body)
        {
            Visit(body);
            return found;
        }

        protected override Expression VisitMember(MemberExpression node)
        {
            found |= node.Expression == entity && node.Member.Name == nameof(IUserOwnedEntity.UserId);
            return base.VisitMember(node);
        }
    }

    private sealed class NoUser : IUserContext
    {
        public Guid? UserId => null;
    }
}
