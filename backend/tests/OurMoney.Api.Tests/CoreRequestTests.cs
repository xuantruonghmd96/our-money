using System.ComponentModel.DataAnnotations;
using System.Text.Json;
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
    public void TransfersRequireDistinctWalletsAndPositiveOptionalAmounts()
    {
        var from = Guid.CreateVersion7();
        var to = Guid.CreateVersion7();
        bool Valid(Guid destination, long? received = null, long? fee = null) => IsValid(new TransferRequest
        {
            FromWalletId = from,
            ToWalletId = destination,
            AmountMinor = 25000,
            ReceivedAmountMinor = received,
            FeeMinor = fee,
            OccurredAt = DateTime.UnixEpoch,
            LocalDate = new DateOnly(1970, 1, 1)
        });

        Assert.True(Valid(to));
        Assert.True(Valid(to, received: 100, fee: 1));
        Assert.False(Valid(from));
        Assert.False(Valid(Guid.Empty));
        Assert.False(Valid(to, received: 0));
        Assert.False(Valid(to, fee: 0));
        Assert.False(Valid(to, fee: -1));
    }

    [Theory]
    [InlineData(null, 1L, false)]
    [InlineData(false, 1L, false)]
    [InlineData(true, 0L, false)]
    [InlineData(true, 1L, true)]
    [InlineData(false, null, true)]
    public void ChangingTheOtherAmountRequiresAnExplicitPairEdit(bool? both, long? pairedAmount, bool valid)
    {
        Assert.Equal(valid, IsValid(new TransactionRequest
        {
            WalletId = Guid.CreateVersion7(),
            CategoryId = Guid.CreateVersion7(),
            AmountMinor = 100,
            PairedAmountMinor = pairedAmount,
            ApplyToPair = both,
            OccurredAt = DateTime.UnixEpoch,
            LocalDate = new DateOnly(1970, 1, 1)
        }));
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

    private sealed record CalendarCase(string Period, string Anchor, string AsOf, int WeekStartsOn, string From, string To);

    public static IEnumerable<object[]> CalendarCases()
    {
        var path = Path.Combine(AppContext.BaseDirectory, "Reports", "calendar.json");
        var cases = JsonSerializer.Deserialize<CalendarCase[]>(File.ReadAllText(path), JsonSerializerOptions.Web)!;
        return cases.Select(c => new object[] { c.Period, c.Anchor, c.AsOf, c.WeekStartsOn, c.From, c.To });
    }

    [Theory]
    [MemberData(nameof(CalendarCases))]
    public void CalendarPeriodsUseHalfOpenBoundsAndOnlyTruncateTheCurrentPeriod(
        string period, string anchor, string asOf, int weekStartsOn, string from, string to)
    {
        var query = new ReportQuery { Period = period, Anchor = DateOnly.Parse(anchor), AsOf = DateOnly.Parse(asOf) };
        Assert.True(IsValid(query));
        var range = query.ResolvePeriod((DayOfWeek)weekStartsOn, new DateOnly(2000, 1, 1));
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
        var wallet = new WalletResponse(Guid.CreateVersion7(), "Visa", "credit", "VND", balance, 0, 0, null, 100, false, false);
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
