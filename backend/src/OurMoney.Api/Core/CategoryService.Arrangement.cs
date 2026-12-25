using System.Data;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed record CategoryParentChange(Guid CategoryId, [property: JsonRequired] Guid? ParentId);

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed record CategoryArrangementRequest(
    [property: JsonRequired] Guid[] OrderedIds,
    [property: JsonRequired] CategoryParentChange[] ParentChanges);

public sealed partial class CategoryService
{
    private IQueryable<User> Account => db.Users.Where(u => u.Id == db.OwnerId);

    public async Task<CategoryWrite> ArrangeAsync(CategoryArrangementRequest request, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var account = await Account.SingleOrDefaultAsync(ct);
        if (account is null) return new(Missing: true);
        var field = await StageArrangementAsync(account, request, clock.GetUtcNow().UtcDateTime, ct);
        if (field is not null) return new(InvalidField: field);
        await db.SaveChangesAsync(ct);
        await tx.CommitAsync(ct);
        return new();
    }

    internal async Task<string?> StageArrangementAsync(User account, CategoryArrangementRequest request,
        DateTime time, CancellationToken ct, bool fromSync = false)
    {
        if (request.OrderedIds is not { Length: > 0 } || request.ParentChanges is null)
            return "orderedIds";
        var orderedIds = request.OrderedIds.ToHashSet();
        if (orderedIds.Count != request.OrderedIds.Length) return "orderedIds";

        var rows = await db.Categories.ToDictionaryAsync(c => c.Id, ct);
        if (orderedIds.Any(id => !rows.ContainsKey(id))) return "orderedIds";

        var proposed = new Dictionary<Guid, Guid?>();
        foreach (var change in request.ParentChanges)
        {
            if (change is null || !orderedIds.Contains(change.CategoryId) || !proposed.TryAdd(change.CategoryId, change.ParentId))
                return "parentId";
            var child = rows[change.CategoryId];
            if (child.OwnerId != account.Id || child.Type == "debt" ||
                (change.ParentId is Guid id && (!rows.TryGetValue(id, out var parent) || parent.Type != child.Type)))
                return "parentId";
        }
        Guid? FinalParent(Category row) => proposed.TryGetValue(row.Id, out var parent) ? parent : row.ParentId;
        foreach (var row in rows.Values)
            if (FinalParent(row) is Guid id && (!rows.TryGetValue(id, out var parent) || FinalParent(parent) is not null))
                return "parentId";

        var moved = proposed.Where(pair => rows[pair.Key].ParentId != pair.Value).ToArray();
        if (fromSync && moved.Any(pair => rows[pair.Key].ClientUpdatedAt >= time)) return "parentId";

        // Detach first when changing several branches. The database validates the tree on every write.
        if (moved.Length > 1)
        {
            var detach = moved.Select(pair => rows[pair.Key]).Where(row => row.ParentId is not null).ToArray();
            foreach (var row in detach)
            {
                row.ParentId = null;
                row.ClientUpdatedAt = time;
            }
            if (detach.Length != 0) await db.SaveChangesAsync(ct);
        }
        foreach (var (id, parent) in moved)
        {
            rows[id].ParentId = parent;
            rows[id].ClientUpdatedAt = time;
        }
        account.CategoryOrder = [..request.OrderedIds,
            ..(account.CategoryOrder ?? []).Where(id => !orderedIds.Contains(id) && rows.ContainsKey(id))];
        account.ClientUpdatedAt = time;
        return null;
    }
}
