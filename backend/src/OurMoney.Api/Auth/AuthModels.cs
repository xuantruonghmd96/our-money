using System.ComponentModel.DataAnnotations;
using System.Text.Json.Serialization;

namespace OurMoney.Api.Auth;

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public class EmailRequest
{
    [Required, EmailAddress, MaxLength(254)]
    [RegularExpression(@"[^\s<>]+", ErrorMessage = "Enter an email address without a display name.")]
    public string Email
    {
        get;
        init => field = value?.Trim() ?? string.Empty;
    } = string.Empty;
}

public class VerificationToken
{
    [Required, MaxLength(2048)]
    public string Token { get; init; } = string.Empty;
}

public sealed class VerifyEmailRequest : VerificationToken
{
    public const int MinimumPasswordLength = 6;

    [Required, PasswordLength(MinimumPasswordLength)]
    public string Password { get; init; } = string.Empty;
}

public sealed class LoginRequest : EmailRequest
{
    [Required, PasswordLength(1)]
    public string Password { get; init; } = string.Empty;
}

// StringLength counts UTF-16 code units. The contract counts Unicode code points.
[AttributeUsage(AttributeTargets.Property)]
internal sealed class PasswordLengthAttribute(int minimum) : ValidationAttribute
{
    public override bool IsValid(object? value)
    {
        if (value is not string password)
        {
            return value is null;
        }

        var length = password.EnumerateRunes().Take(129).Count();
        return length >= minimum && length <= 128;
    }

    public override string FormatErrorMessage(string name) =>
        $"The password must contain between {minimum} and 128 characters.";
}

public sealed record SessionResponse(Guid UserId, string Email, string TokenType, string AccessToken, int ExpiresIn);

public class LinkRequest
{
    public Guid UserId { get; init; }
    [Required, MaxLength(2048)]
    public string Token { get; init; } = string.Empty;
}

public sealed class ResetRequest : LinkRequest
{
    [Required, PasswordLength(VerifyEmailRequest.MinimumPasswordLength)]
    public string Password { get; init; } = string.Empty;
}

public sealed class GoogleRequest
{
    [Required, MaxLength(8192)]
    public string IdToken { get; init; } = string.Empty;
    [MaxLength(2048)]
    public string? EmailProof { get; init; }
}

public sealed class GoogleReauthRequest
{
    [Required, MaxLength(8192)]
    public string IdToken { get; init; } = string.Empty;
    public required Guid ExpectedUserId { get; init; }
}
