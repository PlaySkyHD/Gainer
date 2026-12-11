using System.Reflection;
using System.Runtime.CompilerServices;

namespace Gainer.ArchitectureTests;

/// <summary>Code rules of backend.instructions.md and of the Sonar gate, checked on the compiled src assemblies.</summary>
[TestClass]
public sealed class CodeConventionTests
{
    private const BindingFlags Declared =
        BindingFlags.DeclaredOnly | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance | BindingFlags.Static;

    // Sonar S107 allows at most 7 parameters per method and constructor.
    private const int MaxParameters = 7;

    // Classes that stay open, with the reason.
    private static readonly string[] UnsealedAllowList =
    [
        // PersistenceModelTests derives a context that maps a probe entity.
        "Gainer.Infrastructure.Persistence.AppDbContext",
        // The compiler declares the class of the top-level statements.
        "Program",
    ];

    // S107 exceptions of ci.yml (job backend): e6 src/Gainer.Api/Mcp/** (tool parameters are the tool's input schema),
    // e7 OAuthController.cs (the authorize endpoint binds the parameters of RFC 6749 and RFC 8707).
    private static readonly string[] ParameterLimitExceptionNamespaces = ["Gainer.Api.Mcp"];
    private static readonly Type[] ParameterLimitExceptionTypes = [typeof(Gainer.Api.Controllers.OAuthController)];

    [TestMethod]
    public void ClassesAreSealedUnlessAbstractStaticOrDerivedFrom()
    {
        HashSet<Type> baseTypes = SourceAssemblies.All
            .SelectMany(assembly => assembly.GetTypes())
            .Select(type => type.BaseType)
            .OfType<Type>()
            .Select(type => type.IsGenericType ? type.GetGenericTypeDefinition() : type)
            .ToHashSet();

        string[] unsealed = SourceAssemblies.WrittenTypes
            .Where(type => type.IsClass && !type.IsAbstract && !type.IsSealed && !baseTypes.Contains(type))
            .Select(SourceAssemblies.Describe)
            .Except(UnsealedAllowList)
            .Order(StringComparer.Ordinal)
            .ToArray();

        Assert.IsEmpty(unsealed, "Seal these classes: " + string.Join(", ", unsealed));
    }

    [TestMethod]
    public void MethodsAndConstructorsTakeAtMostSevenParameters()
    {
        string[] violations = SourceAssemblies.WrittenTypes
            .Where(type => !typeof(Delegate).IsAssignableFrom(type) && !IsParameterLimitException(type))
            .SelectMany(type => type.GetMethods(Declared).Cast<MethodBase>().Concat(type.GetConstructors(Declared)))
            .Where(method => method.GetParameters().Length > MaxParameters
                && !SourceAssemblies.IsGenerated(method)
                && !IsFixedByBaseOrInterface(method)
                && !IsPositionalRecordConstructor(method))
            .Select(method => $"{SourceAssemblies.Describe(method.DeclaringType!)}.{method.Name} ({method.GetParameters().Length})")
            .Order(StringComparer.Ordinal)
            .ToArray();

        Assert.IsEmpty(violations, "More than 7 parameters (S107): " + string.Join(", ", violations));
    }

    [TestMethod]
    public void NestedTypeMembersDoNotShareNamesWithStaticMembersOrTypesOfOuterTypes()
    {
        List<string> violations = [];
        foreach (Type nested in SourceAssemblies.WrittenTypes.Where(type => type.DeclaringType is not null))
        {
            HashSet<string> inner = MemberNames(nested, Declared).ToHashSet(StringComparer.Ordinal);
            for (Type? outer = nested.DeclaringType; outer is not null; outer = outer.DeclaringType)
            {
                IEnumerable<string> shared = MemberNames(outer, Declared & ~BindingFlags.Instance)
                    .Where(name => name != nested.Name && inner.Contains(name));
                violations.AddRange(shared.Distinct().Select(name =>
                    $"{SourceAssemblies.Describe(nested)}.{name} shadows {SourceAssemblies.Describe(outer)}.{name}"));
            }
        }

        Assert.IsEmpty(violations, "Rename (S3218): " + string.Join(", ", violations));
    }

    [TestMethod]
    public void DecimalConstantsOnlyTheirTypeReadsAreLocal()
    {
        // Public limits stay fields: patterns and other types need them as constants.
        string[] fields = SourceAssemblies.WrittenTypes
            .SelectMany(type => type.GetFields(Declared))
            .Where(field => !field.IsPublic && field.IsDefined(typeof(DecimalConstantAttribute), inherit: false))
            .Select(field => $"{SourceAssemblies.Describe(field.DeclaringType!)}.{field.Name}")
            .Order(StringComparer.Ordinal)
            .ToArray();

        // A const decimal field compiles to a static readonly field that Sonar counts as a line never run.
        Assert.IsEmpty(fields, "Declare these as local const in the method: " + string.Join(", ", fields));
    }

    // Names a nested type can shadow: fields, properties, events, methods and nested types, without
    // accessors, constructors, operators and members the compiler or an override fixes.
    private static IEnumerable<string> MemberNames(Type type, BindingFlags flags) =>
        type.GetMembers(flags)
            .Where(member => member.MemberType is MemberTypes.Field or MemberTypes.Property or MemberTypes.Event
                or MemberTypes.Method or MemberTypes.NestedType)
            .Where(member => !SourceAssemblies.IsGenerated(member))
            .Where(member => member is not MethodBase method || (!method.IsSpecialName && !IsFixedByBaseOrInterface(method)))
            .Select(member => member.Name);

    private static bool IsParameterLimitException(Type type)
    {
        Type outermost = type;
        while (outermost.DeclaringType is { } declaring)
        {
            outermost = declaring;
        }

        return ParameterLimitExceptionTypes.Contains(outermost)
            || ParameterLimitExceptionNamespaces.Any(prefix => type.Namespace == prefix
                || type.Namespace?.StartsWith(prefix + ".", StringComparison.Ordinal) == true);
    }

    // Sonar does not count the parameter list of a positional record. Its constructor has the parameters of
    // the Deconstruct method the compiler adds; an explicit record constructor counts.
    private static bool IsPositionalRecordConstructor(MethodBase method)
    {
        if (method is not ConstructorInfo constructor)
        {
            return false;
        }

        MethodInfo? deconstruct = constructor.DeclaringType!
            .GetMethods(Declared)
            .SingleOrDefault(candidate => candidate.Name == "Deconstruct" && SourceAssemblies.IsGenerated(candidate));
        return deconstruct is not null && deconstruct.GetParameters()
            .Select(parameter => (parameter.Name, parameter.ParameterType.GetElementType()))
            .SequenceEqual(constructor.GetParameters().Select(parameter => (parameter.Name, (Type?)parameter.ParameterType)));
    }

    // An override or interface implementation cannot choose its signature or name.
    private static bool IsFixedByBaseOrInterface(MethodBase method)
    {
        if (method is not MethodInfo info)
        {
            return false;
        }

        if (info.GetBaseDefinition() != info)
        {
            return true;
        }

        Type declaringType = info.DeclaringType!;
        return !declaringType.IsInterface && declaringType.GetInterfaces()
            .Any(contract => declaringType.GetInterfaceMap(contract).TargetMethods.Contains(info));
    }
}
