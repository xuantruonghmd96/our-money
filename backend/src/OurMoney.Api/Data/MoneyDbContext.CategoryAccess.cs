using Microsoft.EntityFrameworkCore;

namespace OurMoney.Api.Data;

public sealed partial class MoneyDbContext
{
    public override int SaveChanges(bool acceptAllChangesOnSuccess)
    {
        var ids = ValidateCategoryWrites();
        if (ids.Length > 0 && Categories.Count(c => ids.Contains(c.Id)) != ids.Length)
        {
            throw new InvalidOperationException("A transaction references an unavailable category.");
        }
        return base.SaveChanges(acceptAllChangesOnSuccess);
    }

    public override async Task<int> SaveChangesAsync(bool acceptAllChangesOnSuccess, CancellationToken cancellationToken = default)
    {
        var ids = ValidateCategoryWrites();
        if (ids.Length > 0 && await Categories.CountAsync(c => ids.Contains(c.Id), cancellationToken) != ids.Length)
        {
            throw new InvalidOperationException("A transaction references an unavailable category.");
        }
        return await base.SaveChangesAsync(acceptAllChangesOnSuccess, cancellationToken);
    }

    // Check existing references in one query through the normal owner and soft-delete filters.
    private Guid[] ValidateCategoryWrites()
    {
        var owner = CurrentOwnerId;
        var references = new HashSet<Guid>();
        foreach (var entry in ChangeTracker.Entries<Transaction>())
        {
            if (entry.State != EntityState.Added && !entry.Property(t => t.CategoryId).IsModified
                && !entry.Property(t => t.OwnerId).IsModified)
            {
                continue;
            }

            if (owner is null || entry.Entity.OwnerId != owner)
            {
                throw new InvalidOperationException("The transaction belongs to another account.");
            }
            references.Add(entry.Entity.CategoryId);
        }

        foreach (var entry in ChangeTracker.Entries<Category>())
        {
            if (entry.State == EntityState.Unchanged)
            {
                continue;
            }

            var category = entry.Entity;
            if (entry.State == EntityState.Added && http.HttpContext is null && category.OwnerId is null
                && SystemCategories.IsDefined(category))
            {
                // Only EF initialization outside an HTTP request may add catalog entries.
                continue;
            }
            if (owner is null || category.OwnerId != owner || entry.Property(c => c.OwnerId).OriginalValue != owner)
            {
                throw new InvalidOperationException("Only the owner can change a custom category.");
            }
            if (references.Contains(category.Id) && (category.IsDeleted || entry.State == EntityState.Deleted))
            {
                throw new InvalidOperationException("A transaction references an unavailable category.");
            }
            if (entry.State == EntityState.Added)
            {
                // The same save can insert a new custom category and a transaction that uses it.
                references.Remove(category.Id);
            }
        }

        return references.ToArray();
    }
}
