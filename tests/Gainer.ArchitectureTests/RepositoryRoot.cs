namespace Gainer.ArchitectureTests;

/// <summary>The checkout the tests run from, found by its solution file.</summary>
internal static class RepositoryRoot
{
    public static string Path { get; } = Find();

    private static string Find()
    {
        for (DirectoryInfo? directory = new(AppContext.BaseDirectory); directory is not null; directory = directory.Parent)
        {
            if (File.Exists(System.IO.Path.Combine(directory.FullName, "Gainer.slnx")))
            {
                return directory.FullName;
            }
        }

        throw new InvalidOperationException("Gainer.slnx not found above " + AppContext.BaseDirectory);
    }
}
