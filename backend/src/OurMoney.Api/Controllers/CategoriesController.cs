using Microsoft.AspNetCore.Mvc;
using OurMoney.Api.Core;
using OurMoney.Api.Data;

namespace OurMoney.Api.Controllers;

[Route("api/v1/categories")]
public sealed class CategoriesController(CategoryService categories) : MoneyController
{
    [HttpGet]
    public Task<List<CategoryResponse>> List(CancellationToken ct) => categories.ListAsync(ct);

    [HttpGet("{id:guid}")]
    public async Task<ActionResult<CategoryResponse>> Get(Guid id, CancellationToken ct) =>
        await categories.GetAsync(id, ct) is { } category ? Ok(Details(category)) : NotFound();

    [HttpPost]
    public async Task<ActionResult<CategoryResponse>> Create(CreateCategoryRequest request, CancellationToken ct)
    {
        var category = await categories.CreateAsync(request, ct);
        return CreatedAtAction(nameof(Get), new { category.Id }, Details(category));
    }

    [HttpPut("{id:guid}")]
    public async Task<ActionResult<CategoryResponse>> Rename(Guid id, RenameRequest request, CancellationToken ct)
    {
        var category = await categories.GetAsync(id, ct);
        if (category is null)
        {
            return NotFound();
        }
        if (category.OwnerId is null)
        {
            return Forbid();
        }

        await categories.RenameAsync(category, request, ct);
        return Ok(Details(category));
    }

    [HttpDelete("{id:guid}")]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct)
    {
        var category = await categories.GetAsync(id, ct);
        if (category is null)
        {
            return NotFound();
        }
        if (category.OwnerId is null)
        {
            return Forbid();
        }

        await categories.DeleteAsync(category, ct);
        return NoContent();
    }

    private static CategoryResponse Details(Category category) =>
        new(category.Id, category.Type, category.Name, category.SystemKey);
}
