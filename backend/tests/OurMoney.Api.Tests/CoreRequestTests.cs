using System.ComponentModel.DataAnnotations;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public class CoreRequestTests
{
    [Theory]
    [InlineData("2024-02", "VND", true)]
    [InlineData("2024-2", "VND", false)]
    [InlineData("2024-02-15", "VND", false)]
    [InlineData("2024-00", "USD", false)]
    [InlineData("2024-01", "usd", false)]
    [InlineData("2024-01", null, false)]
    public void AllWalletReportsRequireACalendarMonthAndCurrency(string month, string? currency, bool valid)
    {
        var request = new ReportQuery { Month = month, Currency = currency };
        Assert.Equal(valid, IsValid(request));
    }

    [Fact]
    public void OneWalletCanSupplyItsOwnCurrency()
    {
        Assert.True(IsValid(new ReportQuery { Month = "2026-12", WalletId = Guid.CreateVersion7() }));
    }

    [Theory]
    [InlineData(0, false)]
    [InlineData(-1, false)]
    [InlineData(1, true)]
    [InlineData(long.MaxValue, true)]
    public void AmountMustBeAPositiveMinorUnitCount(long amount, bool valid)
    {
        var request = new TransactionRequest
        {
            WalletId = Guid.CreateVersion7(),
            CategoryId = Guid.CreateVersion7(),
            AmountMinor = amount,
            OccurredAt = DateTime.UnixEpoch,
            LocalDate = new DateOnly(1970, 1, 1)
        };
        Assert.Equal(valid, IsValid(request));
    }

    private static bool IsValid(object request) =>
        Validator.TryValidateObject(request, new ValidationContext(request), null, validateAllProperties: true);
}
