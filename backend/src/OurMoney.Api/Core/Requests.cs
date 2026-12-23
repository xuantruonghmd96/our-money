using System.ComponentModel.DataAnnotations;
using System.Text.Json.Serialization;
using Microsoft.AspNetCore.Mvc;

namespace OurMoney.Api.Core;

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public class RenameRequest
{
    [Required, RegularExpression(@"[^\0]+")]
    public string Name { get; init; } = string.Empty;
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class CreateWalletRequest : RenameRequest, IValidatableObject
{
    [Required, AllowedValues("regular", "credit")]
    public string Type { get; init; } = "regular";

    [Required, RegularExpression("[A-Z]{3}")]
    public string Currency { get; init; } = string.Empty;

    public string? Icon { get; init; }

    [JsonNumberHandling(JsonNumberHandling.Strict)]
    [Range(typeof(long), "0", "9223372036854775807")]
    public long? CreditLimitMinor { get; init; }

    [JsonNumberHandling(JsonNumberHandling.Strict)]
    public long OpeningBalanceMinor { get; init; }
    public DateOnly? LocalDate { get; init; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (Type != "credit" && CreditLimitMinor.HasValue)
            yield return new ValidationResult("Only credit wallets have a limit.", ["creditLimitMinor"]);
        if (OpeningBalanceMinor == long.MinValue || (Type == "credit" && OpeningBalanceMinor > 0))
            yield return new ValidationResult("Enter a valid signed opening balance.", ["openingBalanceMinor"]);
        if (OpeningBalanceMinor != 0 && LocalDate is null)
            yield return new ValidationResult("Supply the local opening date.", ["localDate"]);
    }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class UpdateWalletRequest : RenameRequest
{
    // A name-only edit from an older client must preserve the icon and limit.
    internal bool HasIcon { get; private set; }
    internal bool HasLimit { get; private set; }
    public string? Icon { get; init { field = value; HasIcon = true; } }

    [JsonNumberHandling(JsonNumberHandling.Strict)]
    [Range(typeof(long), "0", "9223372036854775807")]
    public long? CreditLimitMinor { get; init { field = value; HasLimit = true; } }

    public bool? IsArchived { get; init; }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public class UpdateCategoryRequest : IValidatableObject
{
    [RegularExpression(@"[^\0]+")]
    public string? Name { get; init; }
    public bool? HiddenFromCreation { get; init; }

    // Omission preserves the old value on rename. Explicit null clears it.
    internal bool HasIcon { get; private set; }
    internal bool HasParent { get; private set; }
    internal bool HasWallets { get; private set; }
    public string? Icon { get; init { field = value; HasIcon = true; } }
    public Guid? ParentId { get; init { field = value; HasParent = true; } }
    public Guid[]? WalletIds { get; init { field = value; HasWallets = true; } }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if ((this is CreateCategoryRequest || Name is not null) && string.IsNullOrWhiteSpace(Name))
            yield return new ValidationResult("Enter a name.", ["name"]);
        if (WalletIds is { } ids && (ids.Length == 0 || ids.Contains(Guid.Empty) || ids.Distinct().Count() != ids.Length))
            yield return new ValidationResult("Choose one or more distinct wallets.", ["walletIds"]);
    }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class MergeCategoryRequest
{
    [Required]
    public Guid? DestinationId { get; init; }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class CreateCategoryRequest : UpdateCategoryRequest
{
    [Required, AllowedValues("income", "expense")]
    public string Type { get; init; } = string.Empty;
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public abstract class DatedRequest : IValidatableObject
{
    [Required]
    public DateTime? OccurredAt { get; init; }

    [Required]
    public DateOnly? LocalDate { get; init; }

    public virtual IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (OccurredAt is { Kind: not DateTimeKind.Utc })
            yield return new ValidationResult("Supply a UTC instant ending in Z.", ["occurredAt"]);
    }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class BalanceRequest : DatedRequest
{
    [Required, JsonNumberHandling(JsonNumberHandling.Strict)]
    public long? NewBalanceMinor { get; init; }
}

public abstract class EntryRequest : DatedRequest
{
    [JsonNumberHandling(JsonNumberHandling.Strict)]
    [Range(typeof(long), "1", "9223372036854775807")]
    public long AmountMinor { get; init; }

    [RegularExpression(@"[^\0]*")]
    public string? Note { get; init { field = value; HasNote = true; } }
    internal bool HasNote { get; private set; }

    public bool? IncludeInReports { get; init; }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class TransferRequest : EntryRequest
{
    [Required]
    public Guid? FromWalletId { get; init; }

    [Required]
    public Guid? ToWalletId { get; init; }

    [JsonNumberHandling(JsonNumberHandling.Strict)]
    [Range(typeof(long), "1", "9223372036854775807")]
    public long? ReceivedAmountMinor { get; init; }

    [JsonNumberHandling(JsonNumberHandling.Strict)]
    [Range(typeof(long), "1", "9223372036854775807")]
    public long? FeeMinor { get; init; }

    public override IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        foreach (var error in base.Validate(validationContext)) yield return error;
        if (FromWalletId == Guid.Empty || ToWalletId == Guid.Empty || FromWalletId == ToWalletId)
            yield return new ValidationResult("Choose two different wallets.", ["toWalletId"]);
    }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class TransactionRequest : EntryRequest
{
    [Required]
    public Guid? WalletId { get; init; }

    [Required]
    public Guid? CategoryId { get; init; }

    internal bool HasEvent { get; private set; }
    public Guid? EventId { get; init { field = value; HasEvent = true; } }
    internal bool HasParticipant { get; private set; }
    public Guid? ParticipantId { get; init { field = value; HasParticipant = true; } }
    public bool? ApplyToPair { get; init; }

    [JsonNumberHandling(JsonNumberHandling.Strict)]
    [Range(typeof(long), "1", "9223372036854775807")]
    public long? PairedAmountMinor { get; init; }

    public override IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        foreach (var error in base.Validate(validationContext)) yield return error;
        if (WalletId == Guid.Empty)
            yield return new ValidationResult("Select a wallet.", ["walletId"]);
        if (CategoryId == Guid.Empty)
            yield return new ValidationResult("Select a category.", ["categoryId"]);
        if (PairedAmountMinor.HasValue && ApplyToPair != true)
            yield return new ValidationResult("Choose both transactions to change the other amount.", ["pairedAmountMinor"]);
    }
}

public class PeriodQuery : IValidatableObject
{
    [FromQuery(Name = "from")]
    public DateTimeOffset? From { get; init; }

    [FromQuery(Name = "to")]
    public DateTimeOffset? To { get; init; }

    [FromQuery(Name = "walletId")]
    public Guid? WalletId { get; init; }

    public virtual IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (From is { } from && from.TimeOfDay != TimeSpan.Zero)
        {
            yield return new ValidationResult("Use local midnight for the start of the period.", ["from"]);
        }
        if (To is { } to && to.TimeOfDay != TimeSpan.Zero)
        {
            yield return new ValidationResult("Use local midnight for the end of the period.", ["to"]);
        }
        if (From?.Date >= To?.Date)
        {
            yield return new ValidationResult("The end date must be after the start date.", ["to"]);
        }
    }
}

public sealed class ReportQuery : PeriodQuery
{
    [FromQuery(Name = "currency"), RegularExpression("[A-Z]{3}")]
    public string? Currency { get; init; }

    public override IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        foreach (var error in base.Validate(validationContext))
        {
            yield return error;
        }
        if (WalletId is null && Currency is null)
        {
            yield return new ValidationResult("Select a reporting currency for all wallets.", ["currency"]);
        }
    }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class EventRequest : RenameRequest, IValidatableObject
{
    [Required]
    public string Icon { get; init; } = string.Empty;
    public DateOnly? StartDate { get; init; }
    public DateOnly? EndDate { get; init; }

    [RegularExpression(@"[^\0]*")]
    public string? Note { get; init; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (StartDate > EndDate)
            yield return new ValidationResult("The end date cannot precede the start date.", ["endDate"]);
    }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class CreateParticipantRequest : RenameRequest
{
    public string? Avatar { get; init; }
}
