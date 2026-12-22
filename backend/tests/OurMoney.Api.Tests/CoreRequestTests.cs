using System.ComponentModel.DataAnnotations;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public class CoreRequestTests
{
    [Fact]
    public void PeriodsAllowOpenBoundsAndCompareLocalDates()
    {
        var start = new DateTimeOffset(2024, 2, 29, 0, 0, 0, TimeSpan.FromHours(7));
        Assert.True(IsValid(new PeriodQuery()));
        Assert.True(IsValid(new PeriodQuery { From = start }));
        Assert.True(IsValid(new PeriodQuery { To = start }));
        Assert.True(IsValid(new PeriodQuery { From = start, To = start.AddDays(1) }));
        Assert.False(IsValid(new PeriodQuery { From = start, To = start.AddDays(-1) }));
        Assert.False(IsValid(new PeriodQuery { From = start, To = new DateTimeOffset(start.Date, TimeSpan.Zero) }));
        Assert.False(IsValid(new PeriodQuery { From = start.AddHours(1) }));
        Assert.False(IsValid(new ReportQuery { To = start.AddMinutes(1), Currency = "USD" }));
    }

    [Fact]
    public void ReportsRequireAValidCurrencyUnlessAWalletSuppliesIt()
    {
        Assert.True(IsValid(new ReportQuery { WalletId = Guid.CreateVersion7() }));
        Assert.True(IsValid(new ReportQuery { Currency = "VND" }));
        Assert.False(IsValid(new ReportQuery { Currency = "usd" }));
        Assert.False(IsValid(new ReportQuery()));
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
