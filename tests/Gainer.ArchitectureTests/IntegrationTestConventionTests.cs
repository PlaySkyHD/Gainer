using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;
using Microsoft.CodeAnalysis.CSharp.Syntax;

namespace Gainer.ArchitectureTests;

/// <summary>
/// Conventions of the Postgres integration tests, read from their source: every test gets its own database
/// copied from the migrated template and runs in parallel without shared state.
/// </summary>
[TestClass]
public sealed class IntegrationTestConventionTests
{
    private const string Fixture = "PostgreSqlTestFixture";

    private static readonly Lazy<SyntaxNode[]> Sources = new(ParseSources);

    [TestMethod]
    public void NoTestOptsOutOfParallelExecution()
    {
        string[] violations = Sources.Value
            .SelectMany(root => root.DescendantNodes().OfType<AttributeSyntax>())
            .Where(attribute => Named(attribute, "DoNotParallelize"))
            .Select(Location)
            .ToArray();

        Assert.IsEmpty(violations, "[DoNotParallelize] in: " + string.Join(", ", violations));
    }

    [TestMethod]
    public void TestClassesKeepNoMutableStaticState()
    {
        ClassDeclarationSyntax[] classes = Sources.Value
            .SelectMany(root => root.DescendantNodes().OfType<ClassDeclarationSyntax>())
            .ToArray();
        HashSet<string> testClasses = classes
            .Where(declaration => declaration.AttributeLists.SelectMany(list => list.Attributes).Any(attribute => Named(attribute, "TestClass")))
            .Select(declaration => declaration.Identifier.ValueText)
            .ToHashSet(StringComparer.Ordinal);

        // All parts of a partial test class count, and so do the types nested in it.
        string[] violations = classes
            .Where(declaration => declaration.AncestorsAndSelf().OfType<ClassDeclarationSyntax>()
                .Any(type => testClasses.Contains(type.Identifier.ValueText)))
            .SelectMany(declaration => declaration.Members)
            .Where(member => member switch
            {
                FieldDeclarationSyntax field => IsStatic(field.Modifiers)
                    && !field.Modifiers.Any(SyntaxKind.ReadOnlyKeyword)
                    && !field.Modifiers.Any(SyntaxKind.ConstKeyword),
                PropertyDeclarationSyntax property => IsStatic(property.Modifiers)
                    && property.AccessorList?.Accessors.Any(accessor => accessor.Keyword.IsKind(SyntaxKind.SetKeyword)) == true,
                _ => false,
            })
            .Select(Location)
            .ToArray();

        Assert.IsEmpty(violations, "Mutable static state shared between tests in: " + string.Join(", ", violations));
    }

    [TestMethod]
    public void OnlyMigrationTestsMigrate()
    {
        // The fixture migrates the template once; a test that migrates itself tests a migration and starts
        // from CreateEmptyDatabaseAsync or from an older migration, never from test setup.
        string[] violations = Sources.Value
            .SelectMany(root => root.DescendantNodes().OfType<InvocationExpressionSyntax>())
            .Where(invocation => InvokedName(invocation) is "MigrateAsync" or "Migrate")
            .Where(invocation => invocation.Ancestors().OfType<ClassDeclarationSyntax>().First().Identifier.ValueText != Fixture)
            .Where(invocation => invocation.Ancestors().OfType<MethodDeclarationSyntax>().FirstOrDefault() is not { } method
                || !IsTestMethod(method))
            .Select(Location)
            .ToArray();

        Assert.IsEmpty(violations, "MigrateAsync outside a [TestMethod]: " + string.Join(", ", violations));
    }

    private static SyntaxNode[] ParseSources()
    {
        string project = Path.Combine(RepositoryRoot.Path, "tests", "Gainer.IntegrationTests");
        string[] skipped = [Path.Combine(project, "bin") + Path.DirectorySeparatorChar, Path.Combine(project, "obj") + Path.DirectorySeparatorChar];
        SyntaxNode[] roots = Directory.EnumerateFiles(project, "*.cs", SearchOption.AllDirectories)
            .Where(path => !skipped.Any(prefix => path.StartsWith(prefix, StringComparison.Ordinal)))
            .Select(path => CSharpSyntaxTree.ParseText(File.ReadAllText(path), path: Path.GetRelativePath(RepositoryRoot.Path, path)).GetRoot())
            .ToArray();
        Assert.IsNotEmpty(roots);
        return roots;
    }

    private static bool Named(AttributeSyntax attribute, string name)
    {
        string written = attribute.Name switch
        {
            QualifiedNameSyntax qualified => qualified.Right.Identifier.ValueText,
            SimpleNameSyntax simple => simple.Identifier.ValueText,
            _ => attribute.Name.ToString(),
        };
        return written == name || written == name + "Attribute";
    }

    private static bool IsStatic(SyntaxTokenList modifiers) => modifiers.Any(SyntaxKind.StaticKeyword);

    private static bool IsTestMethod(MethodDeclarationSyntax method) =>
        method.AttributeLists.SelectMany(list => list.Attributes).Any(attribute => Named(attribute, "TestMethod"));

    private static string? InvokedName(InvocationExpressionSyntax invocation) => invocation.Expression switch
    {
        MemberAccessExpressionSyntax access => access.Name.Identifier.ValueText,
        SimpleNameSyntax name => name.Identifier.ValueText,
        _ => null,
    };

    private static string Location(SyntaxNode node)
    {
        FileLinePositionSpan span = node.GetLocation().GetLineSpan();
        return $"{span.Path}:{span.StartLinePosition.Line + 1}";
    }
}
