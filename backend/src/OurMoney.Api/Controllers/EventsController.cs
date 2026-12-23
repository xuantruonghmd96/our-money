using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/events")]
public sealed class EventsController(EventService events) : MoneyController
{
    [HttpGet]
    public Task<List<EventResponse>> List(CancellationToken ct) => events.ListAsync(ct);

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<EventResponse>> Get(Guid id, CancellationToken ct) =>
        await events.GetAsync(id, ct) is { } item ? Ok(item) : NotFound();

    [HttpGet("{id:guid}/impact")]
    public async Task<ActionResult<ReferenceImpact>> Impact(Guid id, CancellationToken ct) =>
        await events.ImpactAsync(id, ct) is { } impact ? Ok(impact) : NotFound();

    [HttpPost]
    public Task<IActionResult> Create(EventRequest request, CancellationToken ct) => Save(null, request, ct);

    [HttpPut("{id:guid}")]
    public Task<IActionResult> Update(Guid id, EventRequest request, CancellationToken ct) => Save(id, request, ct);

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct) =>
        await events.DeleteAsync(id, ct) ? NoContent() : NotFound();

    private async Task<IActionResult> Save(Guid? id, EventRequest request, CancellationToken ct)
    {
        var (item, invalidIcon) = await events.SaveAsync(id, request, ct);
        if (invalidIcon)
        {
            ModelState.AddModelError("icon", "Choose an available icon.");
            return ValidationProblem(ModelState);
        }
        if (item is null) return NotFound();
        return id is null ? CreatedAtAction(nameof(Get), new { item.Id }, item) : Ok(item);
    }
}
