using Microsoft.EntityFrameworkCore;

namespace OurMoney.Api.Data;

public sealed partial class MoneyDbContext
{
    public override int SaveChanges(bool acceptAllChangesOnSuccess)
    {
        var (references, deletions) = ValidateCategoryWrites();
        if ((references.Length > 0 && Categories.Count(c => references.Contains(c.Id)) != references.Length)
            || (deletions.Length > 0 && LiveReferences(deletions).Any()))
        {
            throw new InvalidOperationException("A transaction references an unavailable category.");
        }
        return base.SaveChanges(acceptAllChangesOnSuccess);
    }

    public override async Task<int> SaveChangesAsync(bool acceptAllChangesOnSuccess, CancellationToken cancellationToken = default)
    {
        var (references, deletions) = ValidateCategoryWrites();
        if ((references.Length > 0 && await Categories.CountAsync(c => references.Contains(c.Id), cancellationToken) != references.Length)
            || (deletions.Length > 0 && await LiveReferences(deletions).AnyAsync(cancellationToken)))
        {
            throw new InvalidOperationException("A transaction references an unavailable category.");
        }
        return await base.SaveChangesAsync(acceptAllChangesOnSuccess, cancellationToken);
    }

    // A deleted wallet hides its transactions without deleting them. Keep the Owner and Live filters.
    private IQueryable<Transaction> LiveReferences(Guid[] categoryIds) =>
        Transactions.IgnoreQueryFilters(["VisibleWallet"]).Where(t => categoryIds.Contains(t.CategoryId));

    private (Guid[] References, Guid[] Deletions) ValidateCategoryWrites()
    {
        var owner = CurrentOwnerId;
        var references = new HashSet<Guid>();
        var deletions = new List<Guid>();
        foreach (var entry in ChangeTracker.Entries<Transaction>())
        {
            var writesReference = entry.State == EntityState.Added
                || entry.Property(t => t.CategoryId).IsModified
                || entry.Property(t => t.OwnerId).IsModified
                || (entry.Property(t => t.IsDeleted).IsModified && !entry.Entity.IsDeleted);
            if (!writesReference)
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
            if (category.IsDeleted || entry.State == EntityState.Deleted)
            {
                if (references.Contains(category.Id))
                {
                    throw new InvalidOperationException("A transaction references an unavailable category.");
                }
                deletions.Add(category.Id);
            }
            if (entry.State == EntityState.Added)
            {
                // The same save can insert a new custom category and a transaction that uses it.
                references.Remove(category.Id);
            }
        }

        return (references.ToArray(), deletions.ToArray());
    }
}
