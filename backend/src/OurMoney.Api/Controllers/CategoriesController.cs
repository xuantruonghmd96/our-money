using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;

namespace OurMoney.Api.Controllers;

[Route("api/v1/categories")]
public sealed class CategoriesController(CategoryService categories) : MoneyController
{
    [HttpGet]
    public Task<List<CategoryResponse>> List([FromQuery] bool includeDebt, CancellationToken ct) =>
        categories.ListAsync(includeDebt, ct);

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<CategoryResponse>> Get(Guid id, CancellationToken ct) =>
        await categories.GetAsync(id, ct) is { } category ? Ok(category) : NotFound();

    [HttpGet("{id:guid}/impact")]
    public async Task<ActionResult<CategoryImpact>> Impact(Guid id, CancellationToken ct) =>
        await categories.ImpactAsync(id, ct) is { } impact ? Ok(impact) : NotFound();

    [HttpPost]
    public async Task<IActionResult> Create(CreateCategoryRequest request, CancellationToken ct) =>
        Result(await categories.SaveAsync(null, request, ct), created: true);

    [HttpPut("{id:guid}")]
    public async Task<IActionResult> Update(Guid id, UpdateCategoryRequest request, CancellationToken ct) =>
        Result(await categories.SaveAsync(id, request, ct));

    [HttpPut("order")]
    public async Task<IActionResult> Arrange(CategoryArrangementRequest request, CancellationToken ct) =>
        Result(await categories.ArrangeAsync(request, ct));

    [HttpPost("{id:guid}/merge")]
    public async Task<IActionResult> Merge(Guid id, MergeCategoryRequest request, CancellationToken ct) =>
        Result(await categories.MergeAsync(id, request.DestinationId!.Value, ct));

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct) =>
        Result(await categories.DeleteAsync(id, ct));

    private IActionResult Result(CategoryWrite write, bool created = false)
    {
        if (write.Missing) return NotFound();
        if (write.Locked) return Forbid();
        if (write.InvalidField is { } field)
        {
            ModelState.AddModelError(field, field switch
            {
                "name" => "Enter a category name.",
                "parentId" => "Choose a root of the same type without creating a third level.",
                "orderedIds" => "Choose available categories without duplicates.",
                "walletIds" => "Choose available wallets.",
                "icon" => "Choose an available icon.",
                _ => "Choose another category of the same type available in every affected wallet."
            });
            return ValidationProblem(ModelState);
        }
        if (write.Category is not { } category) return NoContent();
        return created ? CreatedAtAction(nameof(Get), new { category.Id }, category) : Ok(category);
    }
}
