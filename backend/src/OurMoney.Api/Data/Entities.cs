using Microsoft.AspNetCore.Identity;

namespace OurMoney.Api.Data;

public interface IBaseRow
{
    Guid Id { get; }
    DateTime ClientUpdatedAt { get; }
    DateTime UpdatedAt { get; }
    bool IsDeleted { get; }
}

public abstract class OwnedRow : IBaseRow
{
    public Guid Id { get; init; }
    public Guid? OwnerId { get; init; }
    public required DateTime ClientUpdatedAt { get; set; }
    public DateTime UpdatedAt { get; private set; }
    public bool IsDeleted { get; set; }
}

public sealed class User : IdentityUser<Guid>, IBaseRow
{
    public string BaseCurrency { get; set; } = "VND";
    public DayOfWeek WeekStartsOn { get; set; } = DayOfWeek.Monday;
    public string Language { get; set; } = "en";
    public Guid[]? CategoryOrder { get; set; }
    public DateTime ClientUpdatedAt { get; set; }
    public DateTime UpdatedAt { get; private set; }
    public bool IsDeleted { get; set; }
}

// Server-managed access, never part of the client-writable sync model.
public sealed class UserIconPack
{
    public required Guid UserId { get; init; }
    public required string PackKey { get; init; }
    public required DateTime GrantedAt { get; set; }
    public required string GrantSource { get; set; }
    public DateTime? RevokedAt { get; set; }
}

public sealed class Wallet : OwnedRow
{
    public required string Name { get; set; }
    public string Type { get; init; } = "regular";
    public required string Currency { get; init; }
    public long? CreditLimitMinor { get; set; }
    public string? Icon { get; set; }
    public bool IsArchived { get; set; }
    public bool ExcludeFromTotal { get; set; }
}

public sealed class Category : OwnedRow
{
    public required string Type { get; init; }
    public string? SystemKey { get; init; }
    public string? Name { get; set; }
    public string? Icon { get; set; }
    public Guid? ParentId { get; set; }
    public bool AppliesToAllWallets { get; set; } = true;
    public string? DebtDirection { get; init; }
}

public sealed class UserCategorySetting : OwnedRow
{
    public required Guid CategoryId { get; init; }
    public bool HiddenFromCreation { get; set; }
    public bool RestrictSystemWallets { get; set; }
}

public sealed class CategoryWallet : OwnedRow
{
    public required Guid CategoryId { get; init; }
    public required Guid WalletId { get; init; }
}

public sealed class Event : OwnedRow
{
    public required string Name { get; set; }
    public required string Icon { get; set; }
    public DateOnly? StartDate { get; set; }
    public DateOnly? EndDate { get; set; }
    public string? Note { get; set; }
}

public sealed class Participant : OwnedRow
{
    public required string Name { get; set; }
    public string? Avatar { get; set; }
}

public sealed class Transaction : OwnedRow
{
    public required Guid WalletId { get; set; }
    public Wallet Wallet { get; private set; } = null!;
    public required Guid CategoryId { get; set; }
    public Category Category { get; private set; } = null!;
    public required long AmountMinor { get; set; }
    public required DateTime OccurredAt { get; set; }
    public required DateOnly LocalDate { get; set; }
    public string? Note { get; set; }
    public string? GeneratedNote { get; set; }
    public bool IncludeInReports { get; set; } = true;
    public bool ReportFlagOverridden { get; set; }
    public Guid? EventId { get; set; }
    public Guid? ParticipantId { get; set; }
    public Guid? TransferDestinationId { get; set; }
    public Guid? TransferFeeId { get; set; }
    public decimal? TransferRate { get; set; }
    public required Guid CreatedBy { get; init; }
    public required Guid LastEditedBy { get; set; }
}
