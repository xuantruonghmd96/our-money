using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/transactions")]
public sealed class TransactionsController(TransactionService transactions) : MoneyController
{
    [HttpGet]
    public async Task<ActionResult<List<TransactionResponse>>> List([FromQuery] TransactionListQuery query, CancellationToken ct) =>
        await transactions.ListAsync(query, ct) is { } items ? Ok(items) : NotFound();

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<TransactionResponse>> Get(Guid id, CancellationToken ct) =>
        await transactions.GetAsync(id, ct) is { } item ? Ok(item) : NotFound();

    [HttpGet("participants")]
    public Task<List<ParticipantChoice>> Participants(CancellationToken ct) => transactions.ParticipantsAsync(ct);

    [HttpGet("{id:guid}/impact")]
    public async Task<ActionResult<TransactionImpact>> Impact(Guid id, [FromQuery] bool deleting, CancellationToken ct) =>
        await transactions.ImpactAsync(id, deleting, ct) is { } impact ? Ok(impact) : NotFound();

    [HttpPost("/api/v1/transfers")]
    public async Task<IActionResult> Transfer(TransferRequest request, CancellationToken ct) =>
        Result(await transactions.TransferAsync(request, ct), created: true);

    [HttpPost("/api/v1/wallets/{id:guid}/adjust-balance")]
    public async Task<IActionResult> AdjustBalance(Guid id, BalanceRequest request, CancellationToken ct) =>
        Result(await transactions.AdjustBalanceAsync(id, request, ct), created: true);

    [HttpPost]
    public async Task<IActionResult> Create(TransactionRequest request, CancellationToken ct) =>
        Result(await transactions.SaveAsync(null, request, ct), created: true);

    [HttpPut("{id:guid}")]
    public async Task<IActionResult> Update(Guid id, TransactionRequest request, CancellationToken ct) =>
        Result(await transactions.SaveAsync(id, request, ct), created: false);

    private IActionResult Result(TransactionWrite result, bool created)
    {
        if (result.Conflict) return Conflict();
        if (result.InvalidField is { } field)
        {
            ModelState.AddModelError(field, "Check the transaction details.");
            return ValidationProblem(ModelState);
        }
        if (result.Item is not { } item) return NotFound();
        return created ? CreatedAtAction(nameof(Get), new { item.Id }, item) : Ok(item);
    }

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, [FromQuery] bool? applyToPair, CancellationToken ct) =>
        await transactions.DeleteAsync(id, applyToPair, ct) switch
        {
            true => NoContent(),
            false => NotFound(),
            null => Conflict()
        };
}
