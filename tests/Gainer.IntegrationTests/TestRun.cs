namespace Gainer.IntegrationTests;

[TestClass]
public static class TestRun
{
    [AssemblyCleanup]
    public static Task StopPostgreSqlAsync() => PostgreSqlTestFixture.StopIfNotReapedAsync();
}
