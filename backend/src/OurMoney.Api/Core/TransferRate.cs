namespace OurMoney.Api.Core;

public static class TransferRate
{
    // Match the web wallet picker's Intl currency precision. The rate is in major units.
    private static decimal Scale(string currency) => currency switch
    {
        "AFN" or "ALL" or "BIF" or "CLP" or "COP" or "DJF" or "GNF" or "HUF" or "IDR" or "IQD"
            or "IRR" or "ISK" or "JPY" or "KMF" or "KPW" or "KRW" or "LAK" or "LBP" or "MGA"
            or "MMK" or "PKR" or "PYG" or "RWF" or "SLL" or "SOS" or "SYP" or "UGX" or "VND"
            or "VUV" or "XAF" or "XOF" or "XPF" or "YER" => 1m,
        "BHD" or "JOD" or "KWD" or "LYD" or "OMR" or "TND" => 1000m,
        "CLF" or "UYW" => 10000m,
        _ => 100m
    };

    public static decimal? Calculate(string from, long sent, string to, long received)
    {
        var rate = decimal.Round(received * Scale(from) / (sent * Scale(to)), 16, MidpointRounding.AwayFromZero);
        // Reject values outside numeric(28,16) before saving either entry.
        return rate is > 0 and < 1_000_000_000_000m ? rate : null;
    }
}
