using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Diagnostics.HealthChecks;

namespace OurMoney.Api.Controllers;

[ApiController]
[Route("health")]
public sealed class HealthController(HealthCheckService checks) : ControllerBase
{
    [HttpGet]
    [Produces("text/plain")]
    [ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
    public async Task<ActionResult<string>> Get(CancellationToken cancellationToken)
    {
        var report = await checks.CheckHealthAsync(cancellationToken);
        var status = report.Status == HealthStatus.Unhealthy
            ? StatusCodes.Status503ServiceUnavailable
            : StatusCodes.Status200OK;
        return StatusCode(status, report.Status.ToString());
    }
}
