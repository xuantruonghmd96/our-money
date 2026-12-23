using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/reports")]
public sealed class ReportsController(ReportService reports) : MoneyController
{
    [HttpGet]
    public async Task<ActionResult<ReportResponse>> Get([FromQuery] ReportQuery query, CancellationToken ct)
    {
        var report = await reports.GetAsync(query, ct);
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

    [HttpGet("debts")]
    public async Task<ActionResult<DebtBalances>> Debts(CancellationToken ct) =>
        await reports.GetDebtsAsync(ct) is { } balances ? Ok(balances) : NotFound();

    [HttpGet("settings")]
    public async Task<ActionResult<ReportSettings>> Settings(CancellationToken ct) =>
        await reports.GetSettingsAsync(ct) is { } settings ? Ok(settings) : NotFound();

    [HttpPut("settings")]
    public async Task<ActionResult<ReportSettings>> UpdateSettings(ReportSettingsRequest request, CancellationToken ct) =>
        await reports.UpdateSettingsAsync(request, ct) is { } settings ? Ok(settings) : NotFound();
}
