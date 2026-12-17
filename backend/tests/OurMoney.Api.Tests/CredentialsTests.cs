using System.ComponentModel.DataAnnotations;
using OurMoney.Api.Auth;
using Xunit;

namespace OurMoney.Api.Tests;

public class CredentialsTests
{
    [Theory]
    [InlineData("me@example.com", 14, false)]
    [InlineData("me@example.com", 15, true)]
    [InlineData(" Me@example.com ", 128, true)]
    [InlineData("me@example.com", 129, false)]
    [InlineData("invalid", 20, false)]
    [InlineData("person <me@example.com>", 20, false)]
    public void ChecksEmailAndSignUpPasswordLength(string email, int length, bool valid)
    {
        var request = new SignUpRequest { Email = email, Password = new string('a', length) };
        Assert.Equal(valid, IsValid(request));
    }

    [Fact]
    public void CountsCodePointsAndPreservesPasswordWhitespace()
    {
        var password = string.Concat(Enumerable.Repeat("🌿", 14));
        Assert.False(IsValid(new SignUpRequest { Email = "me@example.com", Password = password }));
        var request = new SignUpRequest { Email = " me@example.com ", Password = password + " " };
        Assert.True(IsValid(request));
        Assert.Equal("me@example.com", request.Email);
        Assert.Equal(password + " ", request.Password);
    }

    private static bool IsValid(EmailRequest request) =>
        Validator.TryValidateObject(request, new ValidationContext(request), null, validateAllProperties: true);
}
