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
        => Result(await wallets.CreateAsync(request, ct), created: true);

    [HttpPut("{id:guid}")]
    public async Task<ActionResult<WalletResponse>> Update(Guid id, UpdateWalletRequest request, CancellationToken ct)
        => Result(await wallets.UpdateAsync(id, request, ct), created: false);

    private ActionResult<WalletResponse> Result(WalletWrite write, bool created)
    {
        if (write.InvalidField is { } field)
        {
            ModelState.AddModelError(field, field == "icon" ? "Choose an available icon." : "Only credit wallets have a limit.");
            return ValidationProblem(ModelState);
        }
        if (write.Wallet is not { } wallet) return NotFound();
        return created ? CreatedAtAction(nameof(Get), new { wallet.Id }, wallet) : Ok(wallet);
    }

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct) =>
        await wallets.DeleteAsync(id, ct) ? NoContent() : NotFound();
}
