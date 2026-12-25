namespace OurMoney.Api.Core;

public static class TransferRate
{
    private static decimal Scale(string currency) => CurrencyMinorUnits.Digits(currency) switch
    {
        0 => 1m,
        3 => 1000m,
        4 => 10000m,
        _ => 100m
    };

    public static decimal? Calculate(string from, long sent, string to, long received)
    {
        var rate = decimal.Round(received * Scale(from) / (sent * Scale(to)), 16, MidpointRounding.AwayFromZero);
        // Reject values outside numeric(28,16) before saving either entry.
        return rate is > 0 and < 1_000_000_000_000m ? rate : null;
    }
}
