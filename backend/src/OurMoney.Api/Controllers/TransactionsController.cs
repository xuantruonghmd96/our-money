using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/transactions")]
public sealed class TransactionsController(TransactionService transactions) : MoneyController
{
    [HttpGet]
    public async Task<ActionResult<List<TransactionResponse>>> List([FromQuery] PeriodQuery query, CancellationToken ct) =>
        await transactions.ListAsync(query, ct) is { } items ? Ok(items) : NotFound();

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<TransactionResponse>> Get(Guid id, CancellationToken ct) =>
        await transactions.GetAsync(id, ct) is { } item ? Ok(item) : NotFound();

    [HttpPost]
    public async Task<ActionResult<TransactionResponse>> Create(TransactionRequest request, CancellationToken ct)
    {
        var item = await transactions.SaveAsync(null, request, ct);
        return item is null ? NotFound() : CreatedAtAction(nameof(Get), new { item.Id }, item);
    }

    [HttpPut("{id:guid}")]
    public async Task<ActionResult<TransactionResponse>> Update(Guid id, TransactionRequest request, CancellationToken ct) =>
        await transactions.SaveAsync(id, request, ct) is { } item ? Ok(item) : NotFound();

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct) =>
        await transactions.DeleteAsync(id, ct) ? NoContent() : NotFound();
}
