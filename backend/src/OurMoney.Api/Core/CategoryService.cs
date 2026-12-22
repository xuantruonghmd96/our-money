using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record CategoryResponse(Guid Id, string Type, string? Name, string? SystemKey);

public sealed class CategoryService(MoneyDbContext db, TimeProvider clock)
{
    public Task<List<CategoryResponse>> ListAsync(CancellationToken ct) =>
        db.IncomeAndExpenseCategories().OrderBy(c => c.Type).ThenBy(c => c.SystemKey).ThenBy(c => c.Name).ThenBy(c => c.Id)
            .Select(c => new CategoryResponse(c.Id, c.Type, c.Name, c.SystemKey)).ToListAsync(ct);

    public Task<Category?> GetAsync(Guid id, CancellationToken ct) =>
        db.IncomeAndExpenseCategories().SingleOrDefaultAsync(c => c.Id == id, ct);

    public async Task<Category> CreateAsync(CreateCategoryRequest request, CancellationToken ct)
    {
        var category = new Category
        {
            OwnerId = db.OwnerId,
            Name = request.Name.Trim(),
            Type = request.Type,
            ClientUpdatedAt = clock.GetUtcNow().UtcDateTime
        };
        db.Categories.Add(category);
        await db.SaveChangesAsync(ct);
        return category;
    }

    public async Task RenameAsync(Category category, RenameRequest request, CancellationToken ct)
    {
        category.Name = request.Name.Trim();
        category.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
    }

    public async Task DeleteAsync(Category category, CancellationToken ct)
    {
        category.IsDeleted = true;
        category.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
    }
}

internal static class CategoryQueries
{
    // The current API contract has no debt type yet.
    public static IQueryable<Category> IncomeAndExpenseCategories(this MoneyDbContext db) =>
        db.Categories.Where(c => c.Type == "income" || c.Type == "expense");
}
