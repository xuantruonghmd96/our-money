using System.ComponentModel.DataAnnotations;
using OurMoney.Api.Auth;
using Xunit;

namespace OurMoney.Api.Tests;

public class CredentialsTests
{
    [Theory]
    [InlineData("me@example.com", 5, false)]
    [InlineData("me@example.com", 6, true)]
    [InlineData(" Me@example.com ", 128, true)]
    [InlineData("me@example.com", 129, false)]
    [InlineData("invalid", 20, false)]
    [InlineData("person <me@example.com>", 20, false)]
    public void ChecksEmailAndSignUpPasswordLength(string email, int length, bool valid)
    {
        var signup = new EmailRequest { Email = email };
        var verify = new VerifyEmailRequest { Token = "test", Password = new string('a', length) };
        Assert.Equal(valid, IsValid(signup) && IsValid(verify));
    }

    [Fact]
    public void CountsCodePointsAndPreservesPasswordWhitespace()
    {
        var password = string.Concat(Enumerable.Repeat("🌿", 5));
        Assert.False(IsValid(new VerifyEmailRequest { Token = "test", Password = password }));
        var request = new VerifyEmailRequest { Token = "test", Password = password + " " };
        Assert.True(IsValid(request));
        Assert.Equal("me@example.com", new EmailRequest { Email = " me@example.com " }.Email);
        Assert.Equal(password + " ", request.Password);
    }

    private static bool IsValid(object request) =>
        Validator.TryValidateObject(request, new ValidationContext(request), null, validateAllProperties: true);
}
