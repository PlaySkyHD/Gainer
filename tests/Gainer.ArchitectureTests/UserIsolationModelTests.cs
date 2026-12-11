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

    [TestMethod]
    public void EveryUserOwnedEntityIsMappedWithItsOwnerAndFilteredByTheCurrentUser()
    {
        DbContextOptions<AppDbContext> options = new DbContextOptionsBuilder<AppDbContext>()
            .UseNpgsql("Host=localhost;Database=architecture_tests")
            .Options;
        using var context = new AppDbContext(options, new NoUser());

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
