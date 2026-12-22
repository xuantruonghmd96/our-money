using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/wallets")]
public sealed class WalletsController(WalletService wallets) : MoneyController
{
    [HttpGet]
    public Task<List<WalletResponse>> List([FromQuery] DateOnly? asOf, CancellationToken ct) =>
        wallets.ListAsync(asOf, ct);

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<WalletResponse>> Get(Guid id, [FromQuery] DateOnly? asOf, CancellationToken ct) =>
        await wallets.GetAsync(id, asOf, ct) is { } wallet ? Ok(wallet) : NotFound();

    [HttpPost]
    public async Task<ActionResult<WalletResponse>> Create(CreateWalletRequest request, CancellationToken ct)
    {
        var wallet = await wallets.CreateAsync(request, ct);
        return CreatedAtAction(nameof(Get), new { wallet.Id }, wallet);
    }

    [HttpPut("{id:guid}")]
    public async Task<ActionResult<WalletResponse>> Rename(Guid id, RenameRequest request, CancellationToken ct) =>
        await wallets.RenameAsync(id, request, ct) is { } wallet ? Ok(wallet) : NotFound();

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct) =>
        await wallets.DeleteAsync(id, ct) ? NoContent() : NotFound();
}
