using System.ComponentModel.DataAnnotations;

namespace OurMoney.Api.Auth;

public abstract class EmailRequest
{
    [Required, EmailAddress, MaxLength(254)]
    [RegularExpression(@"[^\s<>]+", ErrorMessage = "Enter an email address without a display name.")]
    public string Email
    {
        get;
        init => field = value?.Trim() ?? string.Empty;
    } = string.Empty;
}

public sealed class SignUpRequest : EmailRequest
{
    public const int MinimumPasswordLength = 15;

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

public sealed record SessionResponse(Guid UserId, string TokenType, string AccessToken, int ExpiresIn);
