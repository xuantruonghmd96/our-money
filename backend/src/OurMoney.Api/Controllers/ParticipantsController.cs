using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/participants")]
public sealed class ParticipantsController(ParticipantService participants) : MoneyController
{
    [HttpGet]
    public Task<List<ParticipantResponse>> List(CancellationToken ct) => participants.ListAsync(ct);

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<ParticipantResponse>> Get(Guid id, CancellationToken ct) =>
        await participants.GetAsync(id, ct) is { } person ? Ok(person) : NotFound();

    [HttpGet("{id:guid}/impact")]
    public async Task<ActionResult<ReferenceImpact>> Impact(Guid id, CancellationToken ct) =>
        await participants.ImpactAsync(id, ct) is { } impact ? Ok(impact) : NotFound();

    [HttpPost]
    public async Task<IActionResult> Create(CreateParticipantRequest request, CancellationToken ct)
    {
        if (await participants.CreateAsync(request, ct) is { } person)
            return CreatedAtAction(nameof(Get), new { person.Id }, person);
        ModelState.AddModelError("avatar", "Choose an available avatar.");
        return ValidationProblem(ModelState);
    }

    [HttpPut("{id:guid}")]
    public async Task<ActionResult<ParticipantResponse>> Update(Guid id, RenameRequest request, CancellationToken ct) =>
        await participants.RenameAsync(id, request, ct) is { } person ? Ok(person) : NotFound();

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct) =>
        await participants.DeleteAsync(id, ct) ? NoContent() : NotFound();
}
