using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed record ParticipantResponse(Guid Id, string Name, string? Avatar);

public sealed class ParticipantService(MoneyDbContext db, TimeProvider clock, IconPackService icons)
{
    public Task<List<ParticipantResponse>> ListAsync(CancellationToken ct) =>
        db.Participants.OrderBy(p => p.Name).ThenBy(p => p.Id)
            .Select(p => new ParticipantResponse(p.Id, p.Name, p.Avatar)).ToListAsync(ct);

    public Task<ParticipantResponse?> GetAsync(Guid id, CancellationToken ct) =>
        db.Participants.Where(p => p.Id == id)
            .Select(p => new ParticipantResponse(p.Id, p.Name, p.Avatar)).SingleOrDefaultAsync(ct);

    public async Task<ReferenceImpact?> ImpactAsync(Guid id, CancellationToken ct) =>
        await db.Participants.AnyAsync(p => p.Id == id, ct)
            ? await ReferenceImpact.CountAsync(db.Transactions.Where(t => t.ParticipantId == id), ct) : null;

    public async Task<ParticipantResponse?> CreateAsync(CreateParticipantRequest request, CancellationToken ct)
    {
        if (!await icons.CanUseAsync(request.Avatar, ct)) return null;
        var person = new Participant
        {
            OwnerId = db.OwnerId,
            Name = request.Name.Trim(),
            Avatar = request.Avatar,
            ClientUpdatedAt = clock.GetUtcNow().UtcDateTime
        };
        db.Participants.Add(person);
        await db.SaveChangesAsync(ct);
        return new(person.Id, person.Name, person.Avatar);
    }

    public async Task<ParticipantResponse?> RenameAsync(Guid id, RenameRequest request, CancellationToken ct)
    {
        var person = await db.Participants.SingleOrDefaultAsync(p => p.Id == id, ct);
        if (person is null) return null;
        person.Name = request.Name.Trim();
        person.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
        return new(person.Id, person.Name, person.Avatar);
    }

    public async Task<bool> DeleteAsync(Guid id, CancellationToken ct)
    {
        var person = await db.Participants.SingleOrDefaultAsync(p => p.Id == id, ct);
        if (person is null) return false;
        person.IsDeleted = true;
        person.ClientUpdatedAt = clock.GetUtcNow().UtcDateTime;
        await db.SaveChangesAsync(ct);
        return true;
    }
}
