using System.Text.Json;

namespace OurMoney.Api.Core;

public static class CurrencyMinorUnits
{
    private static readonly Dictionary<string, int> Table = Load();

    public static int Digits(string currency) => Table.GetValueOrDefault(currency, Table["DEFAULT"]);

    private static Dictionary<string, int> Load()
    {
        using var stream = typeof(CurrencyMinorUnits).Assembly.GetManifestResourceStream("OurMoney.Api.CurrencyMinorUnits.json")!;
        return JsonSerializer.Deserialize<Dictionary<string, int>>(stream)!;
    }
}
