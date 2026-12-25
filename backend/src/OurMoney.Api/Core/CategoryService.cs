using System.Data;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record CategoryResponse(Guid Id, string Type, string? Name, string? SystemKey,
    string? Icon, Guid? ParentId, Guid[]? WalletIds, bool HiddenFromCreation,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] int? SortOrder = null);
public sealed record CategoryImpact(int TransactionCount, int ChildCount, Guid[] WalletIds);
public sealed record CategoryWrite(CategoryResponse? Category = null, string? InvalidField = null, bool Locked = false, bool Missing = false);

public sealed partial class CategoryService(MoneyDbContext db, TimeProvider clock, IconPackService icons)
{
    private IQueryable<CategoryResponse> Details(IQueryable<Category> categories) =>
        categories.Select(c => new CategoryResponse(c.Id, c.Type, c.Name, c.SystemKey, c.Icon, c.ParentId,
            c.AppliesToAllWallets && !db.UserCategorySettings.Any(s => s.CategoryId == c.Id && s.RestrictSystemWallets)
                ? null : db.CategoryWallets.Where(a => a.CategoryId == c.Id)
                    .OrderBy(a => a.WalletId).Select(a => a.WalletId).ToArray(),
            db.UserCategorySettings.Any(s => s.CategoryId == c.Id && s.HiddenFromCreation)));

    public async Task<List<CategoryResponse>> ListAsync(bool includeDebt, CancellationToken ct)
    {
        await using var snapshot = await db.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, ct);
        var orderedIds = await Account.Select(u => u.CategoryOrder).SingleOrDefaultAsync(ct);
        var rows = await Details((includeDebt ? db.Categories : db.IncomeAndExpenseCategories())
            .OrderBy(c => c.Type).ThenBy(c => c.SystemKey).ThenBy(c => c.Name).ThenBy(c => c.Id)).ToListAsync(ct);
        await snapshot.CommitAsync(ct);
        if (orderedIds is not { Length: > 0 }) return rows;

        var rank = orderedIds.Select((id, index) => (id, index)).ToDictionary(row => row.id, row => row.index);
        return rows.Select(row => rank.TryGetValue(row.Id, out var index) ? row with { SortOrder = index } : row).ToList();
    }

    public Task<CategoryResponse?> GetAsync(Guid id, CancellationToken ct, bool includeDebt = false) =>
        Details((includeDebt ? db.Categories : db.IncomeAndExpenseCategories()).Where(c => c.Id == id)).SingleOrDefaultAsync(ct);

    // A wallet tombstone hides history, but its live entries still block deletion and must move on merge.
    private IQueryable<Transaction> References(Guid id) =>
        db.Transactions.IgnoreQueryFilters(["VisibleWallet"]).Where(t => t.CategoryId == id);

    public async Task<CategoryImpact?> ImpactAsync(Guid id, CancellationToken ct)
    {
        if (!await db.Categories.AnyAsync(c => c.Id == id, ct)) return null;
        var counts = await References(id).GroupBy(t => t.WalletId)
            .Select(g => new { WalletId = g.Key, Count = g.Count() }).ToListAsync(ct);
        return new(counts.Sum(g => g.Count), await db.Categories.CountAsync(c => c.ParentId == id, ct),
            counts.Select(g => g.WalletId).ToArray());
    }

    public async Task<CategoryWrite> SaveAsync(Guid? id, UpdateCategoryRequest request, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var now = clock.GetUtcNow().UtcDateTime;
        Category category;
        if (id is null && request is CreateCategoryRequest create)
        {
            category = new Category { OwnerId = db.OwnerId, Type = create.Type, ClientUpdatedAt = now };
            db.Categories.Add(category);
        }
        else
        {
            var current = await db.Categories.SingleOrDefaultAsync(c => c.Id == id, ct);
            if (current is null) return new(Missing: true);
            if (current.OwnerId is null && (request.Name is not null || request.HasIcon || request.HasParent))
                return new(Locked: true);
            if (current.OwnerId is not null && request.Name is null)
                return new(InvalidField: "name");
            category = current;
        }

        if (request.HasIcon && request.Icon != category.Icon && !await icons.CanUseAsync(request.Icon, ct))
            return new(InvalidField: "icon");
        if (!await CanUseParentAsync(category, request.ParentId, ct))
            return new(InvalidField: "parentId");

        if (request.HasWallets)
        {
            var existing = await db.CategoryWallets.Where(a => a.CategoryId == category.Id).ToListAsync(ct);
            var selected = request.WalletIds?.ToHashSet() ?? [];
            var added = selected.Except(existing.Select(a => a.WalletId)).ToArray();
            if (added.Length != 0 && await db.Wallets.CountAsync(w => added.Contains(w.Id) && !w.IsArchived, ct) != added.Length)
                return new(InvalidField: "walletIds");

            if (category.OwnerId is not null) category.AppliesToAllWallets = request.WalletIds is null;
            foreach (var assignment in existing.Where(a => !selected.Contains(a.WalletId)))
            {
                assignment.IsDeleted = true;
                assignment.ClientUpdatedAt = now;
            }
            foreach (var walletId in added)
            {
                db.CategoryWallets.Add(new CategoryWallet
                {
                    OwnerId = db.OwnerId,
                    CategoryId = category.Id,
                    WalletId = walletId,
                    ClientUpdatedAt = now
                });
            }
        }

        if (category.OwnerId is not null)
        {
            category.Name = request.Name!.Trim();
            category.ClientUpdatedAt = now;
            if (request.HasIcon) category.Icon = request.Icon;
            if (request.HasParent) category.ParentId = request.ParentId;
        }
        if (request.HiddenFromCreation.HasValue || (category.OwnerId is null && request.HasWallets))
            await SaveSettingsAsync(category, request, now, ct);

        await db.SaveChangesAsync(ct);
        var saved = await Details(db.Categories.Where(c => c.Id == category.Id)).SingleAsync(ct);
        await tx.CommitAsync(ct);
        return new(saved);
    }

    private async Task SaveSettingsAsync(Category category, UpdateCategoryRequest request, DateTime now, CancellationToken ct)
    {
        var settings = await db.UserCategorySettings.SingleOrDefaultAsync(s => s.CategoryId == category.Id, ct);
        var hidden = request.HiddenFromCreation ?? settings?.HiddenFromCreation ?? false;
        // Custom categories already store wallet scope on their own private row.
        var restricted = category.OwnerId is null && (request.HasWallets
            ? request.WalletIds is not null : settings?.RestrictSystemWallets == true);
        if (settings is null)
        {
            if (!hidden && !restricted) return;
            settings = new UserCategorySetting { OwnerId = db.OwnerId, CategoryId = category.Id, ClientUpdatedAt = now };
            db.UserCategorySettings.Add(settings);
        }
        settings.HiddenFromCreation = hidden;
        settings.RestrictSystemWallets = restricted;
        settings.ClientUpdatedAt = now;
    }

    public async Task<CategoryWrite> DeleteAsync(Guid id, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var category = await db.Categories.SingleOrDefaultAsync(c => c.Id == id, ct);
        if (category is null) return new(Missing: true);
        if (category.OwnerId is null) return new(Locked: true);
        await StageDeletionAsync(category, clock.GetUtcNow().UtcDateTime, ct);
        // The context and database both guard against live references.
        await db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return new();
    }

    internal async Task<bool> CanUseParentAsync(Category category, Guid? parent, CancellationToken ct) =>
        parent is null || (parent != category.Id && await db.Categories.AnyAsync(c =>
            c.Id == parent && c.Type == category.Type && c.ParentId == null, ct)
            && !await db.Categories.AnyAsync(c => c.ParentId == category.Id, ct));

    internal async Task StageDeletionAsync(Category category, DateTime timestamp, CancellationToken ct)
    {
        var id = category.Id;
        foreach (var child in await db.Categories.Where(c => c.ParentId == id).ToListAsync(ct))
        {
            child.ParentId = null;
            if (child.ClientUpdatedAt < timestamp) child.ClientUpdatedAt = timestamp;
        }
        var assignments = await db.CategoryWallets.Where(a => a.CategoryId == id).ToListAsync(ct);
        foreach (var assignment in assignments)
        {
            assignment.IsDeleted = true;
            if (assignment.ClientUpdatedAt < timestamp) assignment.ClientUpdatedAt = timestamp;
        }
        var settings = await db.UserCategorySettings.SingleOrDefaultAsync(s => s.CategoryId == id, ct);
        if (settings is not null)
        {
            settings.IsDeleted = true;
            if (settings.ClientUpdatedAt < timestamp) settings.ClientUpdatedAt = timestamp;
        }
        category.IsDeleted = true;
        category.ClientUpdatedAt = timestamp;
    }

    internal static bool CanMerge(Guid sourceId, string sourceType, CategoryResponse destination) =>
        sourceId != destination.Id && sourceType is "income" or "expense" && sourceType == destination.Type;

    public async Task<CategoryWrite> MergeAsync(Guid id, Guid destinationId, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var source = await db.Categories.SingleOrDefaultAsync(c => c.Id == id, ct);
        if (source is null) return new(Missing: true);
        if (source.Type == "debt") return new(Locked: true);
        var destination = await GetAsync(destinationId, ct);
        if (destination is null) return new(Missing: true);
        var entries = References(id);
        if (!CanMerge(id, source.Type, destination) ||
            (destination.WalletIds is { } wallets && await entries.AnyAsync(t => !wallets.Contains(t.WalletId), ct)))
            return new(InvalidField: "destinationId");

        var now = clock.GetUtcNow().UtcDateTime;
        await entries.ExecuteUpdateAsync(set => set
            .SetProperty(t => t.CategoryId, destinationId)
            .SetProperty(t => t.LastEditedBy, db.OwnerId)
            .SetProperty(t => t.ClientUpdatedAt, now), ct);
        await tx.CommitAsync(ct);
        return new();
    }
}

internal static class CategoryQueries
{
    public static IQueryable<Category> IncomeAndExpenseCategories(this MoneyDbContext db) =>
        db.Categories.Where(c => c.Type == "income" || c.Type == "expense");
}
