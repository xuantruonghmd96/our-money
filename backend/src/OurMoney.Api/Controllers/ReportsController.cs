using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/reports")]
public sealed class ReportsController(ReportService reports) : MoneyController
{
    [HttpGet("monthly")]
    public async Task<ActionResult<MonthlyReport>> Monthly([FromQuery] ReportQuery query, CancellationToken ct)
    {
        var report = await reports.GetMonthlyAsync(query, ct);
        if (report is null)
        {
            return NotFound();
        }
        if (query.Currency is not null && query.Currency != report.Currency)
        {
            ModelState.AddModelError("currency", "Use the selected wallet's currency.");
            return ValidationProblem(ModelState);
        }
        return Ok(report);
    }
}
