using System.Data;
using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Core;

public sealed partial class TransactionService
{
    public async Task<TransactionWrite> AdjustBalanceAsync(Guid id, BalanceRequest request, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var wallet = await wallets.GetAsync(id, request.LocalDate, ct);
        if (wallet is null || wallet.IsArchived) return new();
        var delta = request.NewBalanceMinor!.Value - wallet.BalanceMinor;
        if (delta == 0 || Math.Abs(delta) > long.MaxValue) return new(InvalidField: "newBalanceMinor");

        var key = delta > 0 ? "income.other" : "expense.other";
        var category = await db.Categories.Where(c => c.SystemKey == key).Select(c => c.Id).SingleAsync(ct);
        var item = Add(id, category, (long)Math.Abs(delta), request, "Balance adjustment");
        item.IncludeInReports = false;
        item.GeneratedNote = "balanceAdjustment";
        await db.SaveChangesAsync(ct);
        var result = await GetAsync(item.Id, ct);
        await tx.CommitAsync(ct);
        return new(result);
    }

    public async Task<TransactionWrite> TransferAsync(TransferRequest request, CancellationToken ct)
    {
        await using var tx = await db.Database.BeginTransactionAsync(IsolationLevel.Serializable, ct);
        var selected = await db.Wallets.Where(w => !w.IsArchived &&
            (w.Id == request.FromWalletId || w.Id == request.ToWalletId)).ToListAsync(ct);
        if (selected.Count != 2) return new();
        var from = selected.Single(w => w.Id == request.FromWalletId);
        var to = selected.Single(w => w.Id == request.ToWalletId);
        var same = from.Currency == to.Currency;
        var received = request.ReceivedAmountMinor ?? request.AmountMinor;
        if (same ? received != request.AmountMinor : !request.ReceivedAmountMinor.HasValue)
            return new(InvalidField: "receivedAmountMinor");
        var rate = TransferRate.Calculate(from.Currency, request.AmountMinor, to.Currency, received);
        if (rate is null) return new(InvalidField: "receivedAmountMinor");

        var keys = new[] { "expense.sent_money", "income.received_money", "expense.other" };
        var ids = await db.Categories.Where(c => keys.Contains(c.SystemKey)).ToDictionaryAsync(c => c.SystemKey!, c => c.Id, ct);
        var incoming = Add(to.Id, ids["income.received_money"], received, request, $"Transfer from {from.Name}");
        incoming.GeneratedNote = "transferFrom";
        var defaultNote = string.IsNullOrWhiteSpace(request.Note);
        var outgoing = Add(from.Id, ids["expense.sent_money"], request.AmountMinor, request,
            defaultNote ? $"Transfer to {to.Name}" : request.Note);
        if (defaultNote) outgoing.GeneratedNote = "transferTo";
        outgoing.TransferDestinationId = incoming.Id;
        outgoing.TransferRate = rate;
        SetReportFlag(incoming, request.IncludeInReports, false);
        SetReportFlag(outgoing, request.IncludeInReports, false);
        if (request.FeeMinor is long fee)
        {
            var charge = Add(from.Id, ids["expense.other"], fee, request, $"Transfer fee from {from.Name} to {to.Name}");
            charge.GeneratedNote = "transferFee";
            outgoing.TransferFeeId = charge.Id;
        }

        await db.SaveChangesAsync(ct);
        var result = await GetAsync(outgoing.Id, ct);
        await tx.CommitAsync(ct);
        return new(result);
    }

    private bool UpdateTransfer(Transaction item, Transaction pair, TransactionRequest request)
    {
        var both = request.ApplyToPair == true;
        var same = item.Wallet.Currency == pair.Wallet.Currency;
        var changedAmount = item.AmountMinor != request.AmountMinor;
        if (same && request.PairedAmountMinor.HasValue) return false;
        if (both && !same && changedAmount && !request.PairedAmountMinor.HasValue) return false;

        if (both)
        {
            // A flag-only edit must preserve each side's distinct note, date and amount.
            if (same && changedAmount) pair.AmountMinor = request.AmountMinor;
            if (request.PairedAmountMinor is long amount) pair.AmountMinor = amount;
            if (request.HasNote && item.Note != request.Note)
            {
                pair.Note = request.Note;
                pair.GeneratedNote = null;
            }
            if (item.LocalDate != request.LocalDate || item.OccurredAt != request.OccurredAt)
            {
                pair.OccurredAt = request.OccurredAt!.Value;
                pair.LocalDate = request.LocalDate!.Value;
            }
            SetReportFlag(pair, request.IncludeInReports);
            Touch(pair);
        }

        if (!changedAmount && !request.PairedAmountMinor.HasValue) return true;
        // Keep the rate on the source regardless of which side was opened for editing.
        var outgoing = item.TransferDestinationId.HasValue ? item : pair;
        var incoming = outgoing == item ? pair : item;
        item.AmountMinor = request.AmountMinor;
        outgoing.TransferRate = TransferRate.Calculate(outgoing.Wallet.Currency, outgoing.AmountMinor,
            incoming.Wallet.Currency, incoming.AmountMinor);
        if (outgoing != item && !both) Touch(outgoing);
        return outgoing.TransferRate.HasValue;
    }
}
