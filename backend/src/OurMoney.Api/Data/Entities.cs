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
    public DateTime ClientUpdatedAt { get; set; }
    public DateTime UpdatedAt { get; private set; }
    public bool IsDeleted { get; set; }
}

public sealed class Wallet : OwnedRow
{
    public required string Name { get; set; }
    public string Type { get; init; } = "regular";
    public required string Currency { get; init; }
}

public sealed class Category : OwnedRow
{
    public required string Type { get; init; }
    public string? SystemKey { get; init; }
    public string? Name { get; set; }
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
    public bool IncludeInReports { get; set; } = true;
    public required Guid CreatedBy { get; init; }
    public required Guid LastEditedBy { get; set; }
}
