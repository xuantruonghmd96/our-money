using System.Net;
using Microsoft.AspNetCore.Mvc.Testing;
using Xunit;

namespace OurMoney.Api.Tests;

public class StartupTests
{
    [Fact]
    public async Task HostStartsAndHandlesAnUnmappedRequest()
    {
        await using var factory = new WebApplicationFactory<Program>();
        using var client = factory.CreateClient();

        using var response = await client.GetAsync("/unmapped-smoke-test");

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }
}
