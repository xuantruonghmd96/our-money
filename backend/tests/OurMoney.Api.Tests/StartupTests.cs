using System.Net;
using System.Net.Http.Json;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Xunit;

namespace OurMoney.Api.Tests;

public class StartupTests
{
    private static WebApplicationFactory<Program> CreateHostWithoutDatabase() =>
        new WebApplicationFactory<Program>().WithWebHostBuilder(builder => builder
            .UseEnvironment("Testing")
            .UseSetting("Auth:JwtPrivateKey", ApiFixture.NewSigningKey())
            .UseSetting("ConnectionStrings:OurMoney", string.Empty));

    [Fact]
    public async Task HealthCheckWorksWithoutDatabaseCredentials()
    {
        await using var factory = CreateHostWithoutDatabase();
        using var client = factory.CreateClient();

        Assert.Equal("Healthy", await client.GetStringAsync("/health"));
    }

    [Fact]
    public async Task ModelValidationRunsWithoutDatabaseCredentials()
    {
        await using var factory = CreateHostWithoutDatabase();
        using var client = factory.CreateClient();

        using var response = await client.PostAsJsonAsync("/api/v1/auth/signup", new { email = "invalid" });

        Assert.Equal(HttpStatusCode.BadRequest, response.StatusCode);
        Assert.Equal("application/problem+json", response.Content.Headers.ContentType?.MediaType);
    }

    [Fact]
    public async Task HostStartsAndHandlesAnUnmappedRequest()
    {
        await using var factory = CreateHostWithoutDatabase();
        using var client = factory.CreateClient();

        using var response = await client.GetAsync("/unmapped-smoke-test");

        Assert.Equal(HttpStatusCode.NotFound, response.StatusCode);
    }
}
