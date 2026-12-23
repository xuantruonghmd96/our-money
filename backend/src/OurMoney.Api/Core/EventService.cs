using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record EventTotal(string Currency, decimal NetMinor);
public sealed record EventResponse(Guid Id, string Name, string Icon, DateOnly? StartDate, DateOnly? EndDate,
    string? Note, EventTotal[] Totals);

public sealed class EventService(MoneyDbContext db, TimeProvider clock, IconPackService icons)
{
    public async Task<List<EventResponse>> ListAsync(CancellationToken ct) =>
        await DetailsAsync(db.Events.OrderBy(e => e.StartDate).ThenBy(e => e.Name).ThenBy(e => e.Id), ct);

    public async Task<EventResponse?> GetAsync(Guid id, CancellationToken ct) =>
        (await DetailsAsync(db.Events.Where(e => e.Id == id), ct)).SingleOrDefault();

    private async Task<List<EventResponse>> DetailsAsync(IQueryable<Event> query, CancellationToken ct)
    {
        var events = await query.AsNoTracking().ToListAsync(ct);
        if (events.Count == 0) return [];

        var ids = events.Select(e => e.Id).ToArray();
        var sums = await db.Transactions.Where(t => t.EventId.HasValue && ids.Contains(t.EventId.Value))
            .GroupBy(t => new { EventId = t.EventId!.Value, t.Wallet.Currency })
            .Select(g => new
            {
                g.Key.EventId,
                g.Key.Currency,
                Net = g.Sum(t => t.Category.Type == "income" || t.Category.DebtDirection == "inflow"
                    ? (decimal)t.AmountMinor : -(decimal)t.AmountMinor)
            }).OrderBy(t => t.Currency).ToListAsync(ct);
        var totals = sums.ToLookup(t => t.EventId, t => new EventTotal(t.Currency, t.Net));
        return events.Select(e => new EventResponse(e.Id, e.Name, e.Icon, e.StartDate, e.EndDate, e.Note,
            totals[e.Id].ToArray())).ToList();
    }

    public async Task<ReferenceImpact?> ImpactAsync(Guid id, CancellationToken ct) =>
        await db.Events.AnyAsync(e => e.Id == id, ct)
            ? await ReferenceImpact.CountAsync(db.Transactions.Where(t => t.EventId == id), ct) : null;

    public async Task<(EventResponse? Item, bool InvalidIcon)> SaveAsync(Guid? id, EventRequest request, CancellationToken ct)
    {
        var item = id is null ? null : await db.Events.SingleOrDefaultAsync(e => e.Id == id, ct);
        if (id.HasValue && item is null) return (null, false);
        if (item?.Icon != request.Icon && !await icons.CanUseAsync(request.Icon, ct)) return (null, true);

        var now = clock.GetUtcNow().UtcDateTime;
        if (item is null)
        {
            item = new Event { Name = request.Name.Trim(), Icon = request.Icon, OwnerId = db.OwnerId, ClientUpdatedAt = now };
            db.Events.Add(item);
        }
        else
        {
            item.Name = request.Name.Trim();
            item.Icon = request.Icon;
            item.ClientUpdatedAt = now;
        }
        item.StartDate = request.StartDate;
        item.EndDate = request.EndDate;
        item.Note = request.Note;
        await db.SaveChangesAsync(ct);
        return (await GetAsync(item.Id, ct), false);
    }

    public async Task<bool> DeleteAsync(Guid id, CancellationToken ct)
    {
        var item = await db.Events.SingleOrDefaultAsync(e => e.Id == id, ct);
        if (item is null) return false;
        item.IsDeleted = true;
        item.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
        return true;
    }
}
