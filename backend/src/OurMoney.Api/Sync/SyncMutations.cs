using System.ComponentModel.DataAnnotations;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Core;
using OurMoney.Api.Data;

namespace OurMoney.Api.Sync;

public sealed partial class SyncMutations(MoneyDbContext db, IconPackService icons, CategoryService categories,
    TransactionService transactions)
{
    internal Task<(string Status, string? Reason)> ApplyAsync(SyncInput input, DateTime time, CancellationToken ct) =>
        input.Data switch
        {
            WalletData data => ApplyOwnedAsync(db.Wallets, input, time, (row, token) => WalletAsync(input.Key.Id, row, data, time, token), ct),
            CategoryData data => ApplyCategoryAsync(input, data, time, ct),
            CategorySettingData data => ApplyOwnedAsync(db.UserCategorySettings, input, time,
                (row, token) => CategorySettingAsync(input.Key.Id, row, data, time, token), ct),
            CategoryWalletData data => ApplyOwnedAsync(db.CategoryWallets, input, time,
                (row, token) => CategoryWalletAsync(input.Key.Id, row, data, time, token), ct),
            EventData data => ApplyOwnedAsync(db.Events, input, time, (row, token) => EventAsync(input.Key.Id, row, data, time, token), ct),
            ParticipantData data => ApplyOwnedAsync(db.Participants, input, time,
                (row, token) => ParticipantAsync(input.Key.Id, row, data, time, token), ct),
            PreferencesData data => ApplyPreferencesAsync(input, data, time, ct),
            _ => Task.FromResult<(string, string?)>(("rejected", "invalid_record"))
        };

    private async Task<(string Status, string? Reason)> ApplyOwnedAsync<T>(DbSet<T> set, SyncInput input, DateTime time,
        Func<T?, CancellationToken, Task<(T? Row, string? Error)>> stage, CancellationToken ct) where T : OwnedRow
    {
        var current = await set.IgnoreQueryFilters(["Live"]).SingleOrDefaultAsync(r => r.Id == input.Key.Id, ct);
        if (current is not null && time <= current.ClientUpdatedAt) return ("unchanged", null);
        if (current is not null && input.IsDeleted)
        {
            Delete(current, time);
            return ("accepted", null);
        }
        var (row, error) = await stage(current, ct);
        if (row is null) return ("rejected", error);
        // A newer wallet snapshot can edit its fields without revealing deleted history.
        row.IsDeleted = input.IsDeleted || row is Wallet { IsDeleted: true };
        row.ClientUpdatedAt = time;
        if (current is null) set.Add(row);
        return ("accepted", null);
    }

    private async Task<(Wallet? Row, string? Error)> WalletAsync(Guid id, Wallet? row, WalletData data,
        DateTime time, CancellationToken ct)
    {
        var request = new CreateWalletRequest
        {
            Name = data.Name,
            Type = data.Type,
            Currency = data.Currency,
            CreditLimitMinor = data.CreditLimitMinor,
            Icon = data.Icon
        };
        if (!Valid(request)) return (null, "invalid_wallet");
        if (row is not null && (row.Type != data.Type || row.Currency != data.Currency)) return (null, "immutable_wallet_fields");
        if (row?.Icon != data.Icon && !await icons.CanUseAsync(data.Icon, ct)) return (null, "icon_unavailable");

        row ??= new Wallet
        {
            Id = id,
            OwnerId = db.OwnerId,
            Name = data.Name,
            Type = data.Type,
            Currency = data.Currency,
            ClientUpdatedAt = time
        };
        row.Name = data.Name.Trim();
        row.Icon = data.Icon;
        row.CreditLimitMinor = data.CreditLimitMinor;
        row.IsArchived = data.IsArchived;
        row.ExcludeFromTotal = data.ExcludeFromTotal;
        return (row, null);
    }

    private async Task<(string Status, string? Reason)> ApplyCategoryAsync(SyncInput input, CategoryData data,
        DateTime time, CancellationToken ct)
    {
        var current = await db.Categories.IgnoreQueryFilters(["Live"]).SingleOrDefaultAsync(c => c.Id == input.Key.Id, ct);
        if (current is { OwnerId: null } || data.SystemKey is not null || data.DebtDirection is not null)
            return ("rejected", "category_locked");
        if (current is not null && time <= current.ClientUpdatedAt) return ("unchanged", null);
        if (current is not null && input.IsDeleted)
        {
            await categories.StageDeletionAsync(current, time, ct);
            return ("accepted", null);
        }
        if (!Valid(new CreateCategoryRequest { Type = data.Type, Name = data.Name, Icon = data.Icon, ParentId = data.ParentId }))
            return ("rejected", "invalid_category");
        if (current is not null && current.Type != data.Type) return ("rejected", "immutable_category_type");
        if (current?.Icon != data.Icon && !await icons.CanUseAsync(data.Icon, ct)) return ("rejected", "icon_unavailable");

        var category = current ?? new Category { Id = input.Key.Id, OwnerId = db.OwnerId, Type = data.Type, ClientUpdatedAt = time };
        if ((current?.ParentId != data.ParentId || current is { IsDeleted: true })
            && !await categories.CanUseParentAsync(category, data.ParentId, ct))
            return ("rejected", "invalid_category_parent");
        category.Name = data.Name!.Trim();
        category.Icon = data.Icon;
        category.ParentId = data.ParentId;
        category.AppliesToAllWallets = data.AppliesToAllWallets;
        category.IsDeleted = input.IsDeleted;
        category.ClientUpdatedAt = time;
        if (current is null) db.Categories.Add(category);
        return ("accepted", null);
    }

    private async Task<(UserCategorySetting? Row, string? Error)> CategorySettingAsync(Guid id, UserCategorySetting? row,
        CategorySettingData data, DateTime time, CancellationToken ct)
    {
        if (row is not null && row.CategoryId != data.CategoryId) return (null, "immutable_category_reference");
        var category = await db.Categories.SingleOrDefaultAsync(c => c.Id == data.CategoryId, ct);
        if (category is null || (category.OwnerId is not null && data.RestrictSystemWallets))
            return (null, "category_unavailable");
        row ??= new UserCategorySetting { Id = id, OwnerId = db.OwnerId, CategoryId = data.CategoryId, ClientUpdatedAt = time };
        row.HiddenFromCreation = data.HiddenFromCreation;
        row.RestrictSystemWallets = data.RestrictSystemWallets;
        return (row, null);
    }

    private async Task<(CategoryWallet? Row, string? Error)> CategoryWalletAsync(Guid id, CategoryWallet? row,
        CategoryWalletData data, DateTime time, CancellationToken ct)
    {
        if (row is not null && (row.CategoryId != data.CategoryId || row.WalletId != data.WalletId))
            return (null, "immutable_assignment");
        var existingAssignment = row is { IsDeleted: false };
        if (!await db.Categories.AnyAsync(c => c.Id == data.CategoryId, ct) ||
            !await db.Wallets.AnyAsync(w => w.Id == data.WalletId && (existingAssignment || !w.IsArchived), ct))
            return (null, "invalid_assignment");
        row ??= new CategoryWallet
        {
            Id = id,
            OwnerId = db.OwnerId,
            CategoryId = data.CategoryId,
            WalletId = data.WalletId,
            ClientUpdatedAt = time
        };
        return (row, null);
    }

    internal async Task<bool> HasValidCategoryScopeAsync(SyncInput[] unit, CancellationToken ct)
    {
        var input = unit[0];
        var categoryId = input.Data switch
        {
            CategoryData => input.Key.Id,
            CategorySettingData data => data.CategoryId,
            CategoryWalletData data => data.CategoryId,
            _ => (Guid?)null
        };
        if (categoryId is not Guid id) return true;
        var category = await db.Categories.SingleOrDefaultAsync(c => c.Id == id, ct);
        if (category is null) return true;
        var restricted = !category.AppliesToAllWallets ||
            await db.UserCategorySettings.AnyAsync(s => s.CategoryId == id && s.RestrictSystemWallets, ct);
        var hasAssignments = await db.CategoryWallets.AnyAsync(a => a.CategoryId == id, ct);
        return restricted == hasAssignments;
    }

    private async Task<(Event? Row, string? Error)> EventAsync(Guid id, Event? row, EventData data, DateTime time, CancellationToken ct)
    {
        if (!Valid(new EventRequest { Name = data.Name, Icon = data.Icon, StartDate = data.StartDate, EndDate = data.EndDate, Note = data.Note }))
            return (null, "invalid_event");
        if (row?.Icon != data.Icon && !await icons.CanUseAsync(data.Icon, ct)) return (null, "icon_unavailable");
        row ??= new Event { Id = id, OwnerId = db.OwnerId, Name = data.Name, Icon = data.Icon, ClientUpdatedAt = time };
        row.Name = data.Name.Trim();
        row.Icon = data.Icon;
        row.Note = data.Note;
        row.StartDate = data.StartDate;
        row.EndDate = data.EndDate;
        return (row, null);
    }

    private async Task<(Participant? Row, string? Error)> ParticipantAsync(Guid id, Participant? row, ParticipantData data,
        DateTime time, CancellationToken ct)
    {
        if (!Valid(new CreateParticipantRequest { Name = data.Name, Avatar = data.Avatar })) return (null, "invalid_participant");
        if (row is not null && row.Avatar != data.Avatar) return (null, "immutable_avatar");
        if (row is null && !await icons.CanUseAsync(data.Avatar, ct)) return (null, "icon_unavailable");
        row ??= new Participant { Id = id, OwnerId = db.OwnerId, Name = data.Name, Avatar = data.Avatar, ClientUpdatedAt = time };
        row.Name = data.Name.Trim();
        return (row, null);
    }

    private async Task<(string Status, string? Reason)> ApplyPreferencesAsync(SyncInput input, PreferencesData data,
        DateTime time, CancellationToken ct)
    {
        if (input.Key.Id != db.OwnerId || input.IsDeleted) return ("rejected", "invalid_preferences");
        var user = await db.Users.SingleAsync(u => u.Id == db.OwnerId, ct);
        if (time <= user.ClientUpdatedAt) return ("unchanged", null);
        var applySettings = data.CategoryArrangement is null || data.ApplyReportingSettings == true;
        if (applySettings && (!Valid(new ReportSettingsRequest { BaseCurrency = data.BaseCurrency, WeekStartsOn = data.WeekStartsOn })
            || data.Language is not ("en" or "vi"))) return ("rejected", "invalid_preferences");
        if (data.CategoryArrangement is { } arrangement)
        {
            var invalid = await categories.StageArrangementAsync(user, arrangement, time, ct, fromSync: true);
            if (invalid is not null)
                return ("rejected", invalid == "parentId" ? "invalid_category_parent" : "category_unavailable");
            if (!applySettings) return ("accepted", null);
        }
        ReportService.ApplySettings(user, data.BaseCurrency, data.WeekStartsOn, time);
        user.Language = data.Language;
        return ("accepted", null);
    }

    private static bool Valid<T>(T request) where T : class =>
        Validator.TryValidateObject(request, new ValidationContext(request), null, validateAllProperties: true);

    private static void Delete(OwnedRow row, DateTime time)
    {
        row.IsDeleted = true;
        if (row.ClientUpdatedAt < time) row.ClientUpdatedAt = time;
    }
}
