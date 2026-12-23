using System.ComponentModel.DataAnnotations;
using OurMoney.Api.Core;
using Xunit;

namespace OurMoney.Api.Tests;

public class CoreRequestTests
{
    [Fact]
    public void EventDatesAreOptionalAndInclusive()
    {
        var day = new DateOnly(2026, 12, 23);
        EventRequest Request(DateOnly? start, DateOnly? end) =>
            new() { Name = "Trip", Icon = "basic.calendar", StartDate = start, EndDate = end };
        Assert.True(IsValid(Request(null, null)));
        Assert.True(IsValid(Request(day, null)));
        Assert.True(IsValid(Request(null, day)));
        Assert.True(IsValid(Request(day, day)));
        Assert.False(IsValid(Request(day, day.AddDays(-1))));
        Assert.False(IsValid(new EventRequest { Name = "Trip" }));
        Assert.False(IsValid(new CreateParticipantRequest { Name = "  " }));
    }

    [Fact]
    public void TransferRatesUseMajorUnitsAndRejectUnrepresentableValues()
    {
        Assert.Equal(25000m, TransferRate.Calculate("USD", 100, "VND", 25000));
        Assert.Equal(0.00004m, TransferRate.Calculate("VND", 25000, "USD", 100));
        Assert.Equal(0.3333333333333333m, TransferRate.Calculate("KWD", 3000, "USD", 100));
        Assert.Null(TransferRate.Calculate("VND", long.MaxValue, "USD", 1));
        Assert.Null(TransferRate.Calculate("USD", 1, "VND", long.MaxValue));
    }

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
    [InlineData("day", "2024-02-29", "2024-02-29", "2024-03-01")]
    [InlineData("week", "2025-01-01", "2024-12-30", "2025-01-06")]
    [InlineData("month", "2024-02-29", "2024-02-01", "2024-03-01")]
    [InlineData("quarter", "2025-12-01", "2025-10-01", "2026-01-01")]
    [InlineData("year", "2025-11-30", "2025-01-01", "2026-01-01")]
    [InlineData("week", "2026-12-20", "2026-12-14", "2026-12-17")]
    [InlineData("month", "2026-12-01", "2026-12-01", "2026-12-17")]
    [InlineData("quarter", "2026-11-30", "2026-10-01", "2026-12-17")]
    [InlineData("year", "2026-01-01", "2026-01-01", "2026-12-17")]
    [InlineData("quarter", "2027-04-01", "2027-04-01", "2027-07-01")]
    public void CalendarPeriodsUseHalfOpenBoundsAndOnlyTruncateTheCurrentPeriod(
        string period, string anchor, string from, string to)
    {
        var query = new ReportQuery { Period = period, Anchor = DateOnly.Parse(anchor) };
        Assert.True(IsValid(query));
        var range = query.ResolvePeriod(DayOfWeek.Monday, new DateOnly(2026, 12, 16));
        Assert.Equal(from, range.From!.Value.ToString("yyyy-MM-dd"));
        Assert.Equal(to, range.To!.Value.ToString("yyyy-MM-dd"));
        Assert.True(IsValid(range));
    }

    [Fact]
    public void DebtTotalsNetEachPersonSeparatelyUsingWideAmounts()
    {
        var large = (decimal)long.MaxValue;
        var totals = DebtTotals.FromBalances([large, -20, 0, large, -10]);
        Assert.Equal(large * 2, totals.TheyOweYouMinor);
        Assert.Equal(30, totals.YouOweMinor);
        Assert.Equal(large * 2 - 30, totals.NetMinor);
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

    [Theory]
    [InlineData("regular", 0, null, true)]
    [InlineData("regular", -10, null, true)]
    [InlineData("regular", long.MinValue, null, false)]
    [InlineData("regular", 0, 100L, false)]
    [InlineData("credit", -10, null, true)]
    [InlineData("credit", -50, 0L, true)]
    [InlineData("credit", 10, 100L, false)]
    [InlineData("credit", 0, -1L, false)]
    public void OpeningRules(string type, long amount, long? limit, bool valid)
    {
        Assert.Equal(valid, IsValid(new CreateWalletRequest
        {
            Name = "Card",
            Type = type,
            Currency = "VND",
            OpeningBalanceMinor = amount,
            CreditLimitMinor = limit,
            LocalDate = new DateOnly(2026, 12, 1)
        }));
        Assert.False(IsValid(new CreateWalletRequest { Name = "Cash", Currency = "VND", OpeningBalanceMinor = 1 }));
    }

    [Theory]
    [InlineData(-150, 150, -50)]
    [InlineData(0, 0, 100)]
    [InlineData(50, 0, 150)]
    public void CreditDetailsUseTheSignedBalance(int balance, int owed, int available)
    {
        var wallet = new WalletResponse(Guid.CreateVersion7(), "Visa", "credit", "VND", balance, 0, 0, null, 100, false);
        Assert.Equal(owed, wallet.AmountOwedMinor);
        Assert.Equal(available, wallet.AvailableCreditMinor);
        Assert.Null((wallet with { CreditLimitMinor = null }).AvailableCreditMinor);
    }

    [Fact]
    public void SelectedWalletsMustBeNonemptyAndDistinct()
    {
        var id = Guid.CreateVersion7();
        bool Valid(Guid[]? ids) => IsValid(new CreateCategoryRequest { Name = "Food", Type = "expense", WalletIds = ids });
        Assert.True(Valid(null));
        Assert.True(Valid([id]));
        Assert.False(Valid([]));
        Assert.False(Valid([Guid.Empty]));
        Assert.False(Valid([id, id]));
    }

    private static bool IsValid(object request) =>
        Validator.TryValidateObject(request, new ValidationContext(request), null, validateAllProperties: true);
}
