using Gainer.Core.Memory;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata;

namespace Gainer.IntegrationTests;

/// <summary>
/// Guards the deletion steps against the EF model: a new table with an account reference fails here until the deletion
/// covers it, so no account data survives a deletion unnoticed.
/// </summary>
[TestClass]
public sealed class AccountDeletionCoverageTests
{
    [TestMethod]
    public void EveryAccountTableOfTheModelHasADeletionStep()
    {
        IModel model = AccountDeletionTables.Model();

        IReadOnlyList<Type> missing = AccountDeletionTables.Missing(model, StepTypes());

        Assert.IsEmpty(
            missing,
            $"Account tables without a deletion step: {string.Join(", ", missing.Select(type => type.Name))}.");
        // The enumeration itself must find the tables, or the guard above would pass on an empty list.
        Assert.IsGreaterThanOrEqualTo(40, AccountDeletionTables.All(model).Count);
        Assert.Contains(
            table => table.EntityType.ClrType == typeof(AppUser),
            AccountDeletionTables.All(model));
    }

    [TestMethod]
    public void GuardReportsAStepThatIsMissing()
    {
        IModel model = AccountDeletionTables.Model();
        Type[] shortened = StepTypes().Where(type => type != typeof(UserMemoryEntry)).ToArray();

        IReadOnlyList<Type> missing = AccountDeletionTables.Missing(model, shortened);

        Assert.AreSequenceEqual(new[] { typeof(UserMemoryEntry) }, missing.ToArray());
    }

    [TestMethod]
    public void StepsNameEveryTypeOnceAndOnlyTypesOfTheModel()
    {
        IModel model = AccountDeletionTables.Model();
        Type[] steps = StepTypes();

        Type[] duplicates = steps.GroupBy(type => type).Where(group => group.Count() > 1).Select(group => group.Key).ToArray();
        Assert.IsEmpty(duplicates, $"Duplicate steps: {string.Join(", ", duplicates.Select(type => type.Name))}.");
        Type[] unknown = steps.Where(type => model.FindEntityType(type) is not { } entity || entity.IsOwned()).ToArray();
        Assert.IsEmpty(unknown, $"Steps for types outside the model: {string.Join(", ", unknown.Select(type => type.Name))}.");
        Assert.DoesNotContain(AccountDeletionTables.AllowedRemainder, steps);
        Assert.AreEqual(typeof(AppUser), steps[^1], "The account row goes last, after every row that references it.");
    }

    private static Type[] StepTypes() => AccountDeletionService.Steps.Select(step => step.EntityType).ToArray();
}
