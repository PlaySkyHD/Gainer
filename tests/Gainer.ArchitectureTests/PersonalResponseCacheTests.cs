using Microsoft.AspNetCore.Mvc;

namespace Gainer.ArchitectureTests;

[TestClass]
public sealed class PersonalResponseCacheTests
{
    // The public share page sets its cache headers per response (SharePageResponses.Apply): the preview image
    // may be cached, the page itself not.
    private static readonly Type[] OwnCachePolicy = [typeof(Gainer.Api.Controllers.SharePageController)];

    [TestMethod]
    public void EveryApiControllerDisablesSharedAndBrowserCaching()
    {
        Type controllerBase = typeof(Gainer.Api.Controllers.AuthenticationController);
        Type[] controllers = controllerBase.Assembly.GetTypes()
            .Where(type => typeof(ControllerBase).IsAssignableFrom(type) && !type.IsAbstract)
            .Except(OwnCachePolicy)
            .ToArray();

        Assert.IsNotEmpty(controllers);
        foreach (Type controller in controllers)
        {
            ResponseCacheAttribute? cache = controller
                .GetCustomAttributes(typeof(ResponseCacheAttribute), inherit: true)
                .Cast<ResponseCacheAttribute>()
                .SingleOrDefault();
            Assert.IsNotNull(cache, $"{controller.FullName} must declare a personal no-store cache policy.");
            Assert.IsTrue(cache.NoStore, $"{controller.FullName} must use no-store.");
            Assert.AreEqual(ResponseCacheLocation.None, cache.Location, $"{controller.FullName} must disable shared caching.");
        }
    }
}
