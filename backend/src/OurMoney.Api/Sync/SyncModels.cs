using System.Text.Json;
using System.Text.Json.Serialization;
using OurMoney.Api.Core;

namespace OurMoney.Api.Sync;

public sealed class SyncOptions
{
    public int MinimumAppVersion { get; init; } = 1;
    public int PullOverlapSeconds { get; init; } = 5;
}

[JsonUnmappedMemberHandling(JsonUnmappedMemberHandling.Disallow)]
public sealed class SyncPush
{
    public required JsonElement[] Changes { get; init; }
}

public sealed record SyncPushResult(IReadOnlyList<SyncResult> Results);
public sealed record SyncResult(int Index, Guid? Id, string Status, string? Reason = null,
    Guid? WalletId = null, DateOnly? LocalDate = null, long? AmountMinor = null);
public sealed record SyncSnapshot(DateTimeOffset? Cursor, IReadOnlyList<SyncRow> Rows);
public sealed record SyncRow(string Entity, Guid Id, Guid? OwnerId, DateTime ClientUpdatedAt, DateTime UpdatedAt,
    bool IsDeleted, object Data);

internal sealed record WalletData(string Name, string Type, string Currency, bool IsArchived, bool ExcludeFromTotal,
    long? CreditLimitMinor = null, string? Icon = null);
internal sealed record CategoryData(string Type, bool AppliesToAllWallets, string? Name = null, string? Icon = null,
    Guid? ParentId = null, string? SystemKey = null, string? DebtDirection = null);
internal sealed record CategorySettingData(Guid CategoryId, bool HiddenFromCreation, bool RestrictSystemWallets);
internal sealed record CategoryWalletData(Guid CategoryId, Guid WalletId);
internal sealed record EventData(string Name, string Icon, DateOnly? StartDate = null, DateOnly? EndDate = null, string? Note = null);
internal sealed record ParticipantData(string Name, string? Avatar = null);
internal sealed record TransactionData(Guid WalletId, Guid CategoryId, long AmountMinor, DateTime OccurredAt, DateOnly LocalDate,
    bool IncludeInReports, bool ReportFlagOverridden, string? Note = null, Guid? EventId = null, Guid? ParticipantId = null,
    Guid? TransferDestinationId = null, Guid? TransferFeeId = null, string? TransferRate = null,
    Guid? CreatedBy = null, Guid? LastEditedBy = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? Origin = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] Guid? CategoryMergeFromId = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] string? GeneratedNote = null);
internal sealed record PreferencesData(string BaseCurrency, int WeekStartsOn, string Language,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] Guid[]? CategoryOrder = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] CategoryArrangementRequest? CategoryArrangement = null,
    [property: JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] bool? ApplyReportingSettings = null);

internal readonly record struct SyncKey(string Entity, Guid Id);
internal sealed record SyncInput(int Index, SyncKey Key, DateTimeOffset ClientUpdatedAt, bool IsDeleted, object? Data, JsonElement RawData)
{
    internal static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web)
    {
        UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow,
        NumberHandling = JsonNumberHandling.Strict,
        PropertyNameCaseInsensitive = false,
        RespectRequiredConstructorParameters = true,
        RespectNullableAnnotations = true,
        AllowDuplicateProperties = false
    };

    private sealed record Change(string Entity, Guid Id, DateTimeOffset ClientUpdatedAt, bool IsDeleted, JsonElement Data);

    internal static SyncInput Parse(JsonElement value, int index)
    {
        var entity = Property(value, "entity").ValueKind == JsonValueKind.String ? Property(value, "entity").GetString()! : "";
        var id = Id(value, "id") ?? Guid.Empty;
        var raw = Property(value, "data");
        try
        {
            var change = value.Deserialize<Change>(Json);
            object? data = change?.Entity switch
            {
                "wallet" => raw.Deserialize<WalletData>(Json),
                "category" => raw.Deserialize<CategoryData>(Json),
                "categorySetting" => raw.Deserialize<CategorySettingData>(Json),
                "categoryWallet" => raw.Deserialize<CategoryWalletData>(Json),
                "event" => raw.Deserialize<EventData>(Json),
                "participant" => raw.Deserialize<ParticipantData>(Json),
                "transaction" => raw.Deserialize<TransactionData>(Json),
                "preferences" => raw.Deserialize<PreferencesData>(Json),
                _ => null
            };
            if (change is not null)
                return new(index, new(entity, id), change.ClientUpdatedAt, change.IsDeleted, data, raw);
        }
        catch (JsonException)
        {
            // A malformed record does not stop unrelated changes in the batch.
        }
        return new(index, new(entity, id), default, false, null, raw);
    }

    internal SyncResult Result(string status, string? reason = null)
    {
        if (status != "rejected" || Key.Entity != "transaction")
            return new(Index, Key.Id == Guid.Empty ? null : Key.Id, status, reason);

        var amount = Property(RawData, "amountMinor");
        var date = Property(RawData, "localDate");
        return new(Index, Key.Id == Guid.Empty ? null : Key.Id, status, reason, Id(RawData, "walletId"),
            date.ValueKind == JsonValueKind.String && DateOnly.TryParseExact(date.GetString(), "yyyy-MM-dd", out var localDate)
                ? localDate : null,
            amount.ValueKind == JsonValueKind.Number && amount.TryGetInt64(out var minor) ? minor : null);
    }

    internal static Guid? Id(JsonElement value, string name)
    {
        var field = Property(value, name);
        return field.ValueKind == JsonValueKind.String && field.TryGetGuid(out var id) ? id : null;
    }

    private static JsonElement Property(JsonElement value, string name) =>
        value.ValueKind == JsonValueKind.Object && value.TryGetProperty(name, out var field) ? field : default;
}
