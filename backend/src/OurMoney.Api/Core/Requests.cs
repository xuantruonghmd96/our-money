using System.ComponentModel.DataAnnotations;
using System.Globalization;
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
public sealed class CreateWalletRequest : RenameRequest
{
    [Required, AllowedValues("regular")]
    public string Type { get; init; } = "regular";

    [Required, RegularExpression("[A-Z]{3}")]
    public string Currency { get; init; } = string.Empty;
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class CreateCategoryRequest : RenameRequest
{
    [Required, AllowedValues("income", "expense")]
    public string Type { get; init; } = string.Empty;
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class TransactionRequest : IValidatableObject
{
    [Required]
    public Guid? WalletId { get; init; }

    [Required]
    public Guid? CategoryId { get; init; }

    [JsonNumberHandling(JsonNumberHandling.Strict)]
    [Range(typeof(long), "1", "9223372036854775807")]
    public long AmountMinor { get; init; }

    [Required]
    public DateTime? OccurredAt { get; init; }

    [Required]
    public DateOnly? LocalDate { get; init; }

    [RegularExpression(@"[^\0]*")]
    public string? Note { get; init; }

    public bool? IncludeInReports { get; init; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (OccurredAt is { Kind: not DateTimeKind.Utc })
        {
            yield return new ValidationResult("Supply a UTC instant ending in Z.", ["occurredAt"]);
        }
        if (WalletId == Guid.Empty)
        {
            yield return new ValidationResult("Select a wallet.", ["walletId"]);
        }
        if (CategoryId == Guid.Empty)
        {
            yield return new ValidationResult("Select a category.", ["categoryId"]);
        }
    }
}

public class MonthQuery
{
    [FromQuery(Name = "month"), Required]
    [RegularExpression(@"(?!0000)[0-9]{4}-(0[1-9]|1[0-2])", ErrorMessage = "Use a calendar month in YYYY-MM format.")]
    public string Month { get; init; } = string.Empty;

    [FromQuery(Name = "walletId")]
    public Guid? WalletId { get; init; }

    internal DateOnly FirstDay => DateOnly.ParseExact(Month + "-01", "yyyy-MM-dd", CultureInfo.InvariantCulture);
}

public sealed class ReportQuery : MonthQuery, IValidatableObject
{
    [FromQuery(Name = "currency"), RegularExpression("[A-Z]{3}")]
    public string? Currency { get; init; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (WalletId is null && Currency is null)
        {
            yield return new ValidationResult("Select a reporting currency for all wallets.", ["currency"]);
        }
    }
}
