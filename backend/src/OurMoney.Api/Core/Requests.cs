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
    public bool ExcludeFromTotal { get; init; }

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
    public bool? ExcludeFromTotal { get; init; }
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

public sealed class TransactionListQuery : PeriodQuery
{
    [FromQuery(Name = "respectWalletExclusions")]
    public bool RespectWalletExclusions { get; init; }
}

public sealed class ReportQuery : PeriodQuery
{
    [FromQuery(Name = "period"), RegularExpression("day|week|month|quarter|year|custom|all|future")]
    public string? Period { get; init; }

    [FromQuery(Name = "anchor")]
    public DateOnly? Anchor { get; init; }

    [FromQuery(Name = "asOf")]
    public DateOnly? AsOf { get; init; }

    [FromQuery(Name = "currency"), RegularExpression("[A-Z]{3}")]
    public string? Currency { get; init; }

    public override IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        foreach (var error in base.Validate(validationContext)) yield return error;
        if (Period is null && WalletId is null && Currency is null)
            yield return new ValidationResult("Select a reporting currency for all wallets.", ["currency"]);
        if (Period is not null && Currency is not null)
            yield return new ValidationResult("Named periods use the account base currency.", ["currency"]);

        if (Period == "custom")
        {
            if (From is null) yield return new ValidationResult("Supply the start of the range.", ["from"]);
            if (To is null) yield return new ValidationResult("Supply the end of the range.", ["to"]);
        }
        else if (Period is not null)
        {
            if (From is not null) yield return new ValidationResult("Only custom ranges accept a start.", ["from"]);
            if (To is not null) yield return new ValidationResult("Only custom ranges accept an end.", ["to"]);
        }
        if (Anchor is not null && Period is null or "all" or "custom" or "future")
            yield return new ValidationResult("Select a calendar period for an anchor.", ["anchor"]);
        if (AsOf is not null && Period is null or "all" or "custom")
            yield return new ValidationResult("Select a calendar period or Future for asOf.", ["asOf"]);
        if (Period == "future" && AsOf == DateOnly.MaxValue)
            yield return new ValidationResult("Select a date before the last supported day.", ["asOf"]);
    }

    public PeriodQuery ResolvePeriod(DayOfWeek weekStartsOn, DateOnly today)
    {
        if (Period is null or "custom" or "all") return this;

        today = AsOf ?? today;
        if (Period == "future")
            return new PeriodQuery { WalletId = WalletId, From = today.AddDays(1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc) };
        var anchor = Anchor ?? today;
        var first = anchor;
        var last = anchor;
        if (Period == "week")
        {
            var start = anchor.DayNumber - ((int)anchor.DayOfWeek - (int)weekStartsOn + 7) % 7;
            first = DateOnly.FromDayNumber(Math.Max(start, 0));
            last = DateOnly.FromDayNumber(Math.Min(start + 6, DateOnly.MaxValue.DayNumber));
        }
        else if (Period != "day")
        {
            var months = Period switch { "month" => 1, "quarter" => 3, "year" => 12, _ => throw new InvalidOperationException() };
            var startMonth = anchor.Month - (anchor.Month - 1) % months;
            var endMonth = startMonth + months - 1;
            first = new DateOnly(anchor.Year, startMonth, 1);
            last = new DateOnly(anchor.Year, endMonth, DateTime.DaysInMonth(anchor.Year, endMonth));
        }

        if (first <= today && today < last) last = today;
        // Calendar bounds represent local dates. At the maximum date no later exclusive bound exists.
        return new PeriodQuery
        {
            WalletId = WalletId,
            From = first.ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc),
            To = last == DateOnly.MaxValue ? null : last.AddDays(1).ToDateTime(TimeOnly.MinValue, DateTimeKind.Utc)
        };
    }
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class ReportSettingsRequest
{
    [Required, RegularExpression("[A-Z]{3}")]
    public string BaseCurrency { get; init; } = string.Empty;

    [Required, Range(0, 6), JsonNumberHandling(JsonNumberHandling.Strict)]
    public int? WeekStartsOn { get; init; }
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
