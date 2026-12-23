using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/icon-packs")]
public sealed class IconPacksController(IconPackService packs) : MoneyController
{
    [HttpGet]
    public Task<string[]> List(CancellationToken ct) => packs.ListAsync(ct);
}
