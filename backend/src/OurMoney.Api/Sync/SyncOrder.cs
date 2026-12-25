using Microsoft.EntityFrameworkCore;
using OurMoney.Api.Data;

namespace OurMoney.Api.Sync;

internal sealed record SyncUnit(SyncInput[] Inputs, HashSet<int> Dependencies, HashSet<int> RequiredUnits, int Priority);

internal static class SyncOrder
{
    internal static async Task<(List<SyncUnit> Ordered, List<SyncUnit> Cycles)> PlanAsync(
        MoneyDbContext db, SyncInput[] inputs, CancellationToken ct)
    {
        var members = inputs.GroupBy(i => i.Key).ToDictionary(g => g.Key, g => g.First().Index);
        var roots = Enumerable.Range(0, inputs.Length).ToArray();
        var categoryUnits = new Dictionary<Guid, int>();
        var transactionIds = inputs.Where(i => i.Key.Entity == "transaction").Select(i => i.Key.Id).Distinct().ToArray();
        foreach (var input in inputs)
        {
            Join(input.Index, members[input.Key]);
            var category = input.Key.Entity switch
            {
                "category" => input.Key.Id,
                "categorySetting" or "categoryWallet" => SyncInput.Id(input.RawData, "categoryId"),
                _ => null
            };
            if (category is Guid categoryId)
            {
                if (!categoryUnits.TryAdd(categoryId, input.Index)) Join(input.Index, categoryUnits[categoryId]);
            }
            if (input.Key.Entity == "transaction")
            {
                JoinTransfer(input.Key.Id, SyncInput.Id(input.RawData, "transferDestinationId"),
                    SyncInput.Id(input.RawData, "transferFeeId"));
            }
        }

        var storedTransactions = new HashSet<Guid>();
        if (transactionIds.Length != 0)
        {
            var links = await db.Transactions.IgnoreQueryFilters(["Live", "VisibleWallet"]).AsNoTracking()
                .Where(t => transactionIds.Contains(t.Id) || transactionIds.Contains(t.TransferDestinationId!.Value)
                    || transactionIds.Contains(t.TransferFeeId!.Value))
                .Select(t => new { t.Id, t.TransferDestinationId, t.TransferFeeId }).ToListAsync(ct);
            foreach (var link in links)
            {
                storedTransactions.Add(link.Id);
                if (link.TransferDestinationId.HasValue) JoinTransfer(link.Id, link.TransferDestinationId, link.TransferFeeId);
            }
        }

        var units = inputs.GroupBy(i => Find(i.Index)).ToDictionary(g => g.Key, g => new SyncUnit(
            g.OrderBy(WithinUnitPriority).ThenBy(i => i.Index).ToArray(), [], [],
            g.Any(i => i.Key.Entity == "category" && i.IsDeleted) ? 3 : g.Min(Priority)));
        foreach (var (root, unit) in units)
        {
            foreach (var dependency in unit.Inputs.SelectMany(input => References(input, storedTransactions)))
            {
                if (members.TryGetValue(dependency, out var parent) && Find(parent) != root)
                {
                    var required = Find(parent);
                    unit.Dependencies.Add(required);
                    unit.RequiredUnits.Add(required);
                }
            }
        }

        var deletedCategories = inputs.Where(i => i.Key.Entity == "category" && i.IsDeleted)
            .Select(i => i.Key.Id).Distinct().ToArray();
        if (deletedCategories.Length > 1)
        {
            var children = await db.Categories.Where(c => deletedCategories.Contains(c.Id)
                    && c.ParentId.HasValue && deletedCategories.Contains(c.ParentId.Value))
                .Select(c => new { c.Id, Parent = c.ParentId!.Value }).ToListAsync(ct);
            foreach (var child in children)
            {
                var parent = Find(members[new("category", child.Parent)]);
                units[parent].Dependencies.Add(Find(members[new("category", child.Id)]));
            }
        }

        var remaining = units.ToDictionary(entry => entry.Key, entry => entry.Value.Dependencies.Count);
        var consumers = units.SelectMany(entry => entry.Value.Dependencies.Select(parent => (parent, child: entry.Key)))
            .ToLookup(edge => edge.parent, edge => edge.child);
        var ready = new PriorityQueue<int, (int Priority, int FirstIndex)>();
        foreach (var root in units.Keys.Where(root => remaining[root] == 0)) Enqueue(root);
        var ordered = new List<SyncUnit>(units.Count);
        while (ready.TryDequeue(out var root, out _))
        {
            ordered.Add(units[root]);
            foreach (var child in consumers[root])
                if (--remaining[child] == 0) Enqueue(child);
        }
        return (ordered, units.Where(entry => remaining[entry.Key] > 0).Select(entry => entry.Value).ToList());

        int Find(int index)
        {
            while (roots[index] != index)
            {
                roots[index] = roots[roots[index]];
                index = roots[index];
            }
            return index;
        }

        void Join(int first, int second) => roots[Find(second)] = Find(first);

        void JoinTransfer(Guid origin, Guid? destination, Guid? fee)
        {
            var supplied = new[] { (Guid?)origin, destination, fee }
                .OfType<Guid>().Select(id => new SyncKey("transaction", id))
                .Where(members.ContainsKey).Select(key => members[key]).ToArray();
            for (var i = 1; i < supplied.Length; i++) Join(supplied[0], supplied[i]);
        }

        void Enqueue(int root) => ready.Enqueue(root, (units[root].Priority, units[root].Inputs.Min(i => i.Index)));
    }

    private static IEnumerable<SyncKey> References(SyncInput input, HashSet<Guid> storedTransactions)
    {
        // An existing transaction's tombstone keeps stored references. A new tombstone needs its submitted references.
        if (input.IsDeleted && input.Key.Entity is not ("categorySetting" or "categoryWallet")
            && (input.Key.Entity != "transaction" || storedTransactions.Contains(input.Key.Id))) yield break;
        var fields = input.Key.Entity switch
        {
            "category" => new[] { ("category", "parentId") },
            "categorySetting" => [("category", "categoryId")],
            "categoryWallet" => [("category", "categoryId"), ("wallet", "walletId")],
            "transaction" => [("wallet", "walletId"), ("category", "categoryId"), ("event", "eventId"), ("participant", "participantId"),
                ("transaction", "transferDestinationId"), ("transaction", "transferFeeId")],
            _ => []
        };
        foreach (var (entity, field) in fields)
            if (SyncInput.Id(input.RawData, field) is Guid id) yield return new(entity, id);
        if (input.Data is PreferencesData { CategoryArrangement: { } arrangement })
        {
            foreach (var id in arrangement.OrderedIds ?? []) yield return new("category", id);
            foreach (var move in arrangement.ParentChanges ?? [])
                if (move?.ParentId is Guid id) yield return new("category", id);
        }
    }

    private static int Priority(SyncInput input) => input.Key.Entity switch
    {
        "wallet" or "event" or "participant" when input.IsDeleted => 4,
        "category" or "categoryWallet" or "categorySetting" when input.IsDeleted => 3,
        "transaction" => 2,
        "category" or "categoryWallet" or "categorySetting" => 1,
        _ => 0
    };

    private static int WithinUnitPriority(SyncInput input) => input.Key.Entity switch
    {
        "category" when input.IsDeleted => 4,
        "category" => 0,
        "categoryWallet" or "categorySetting" when input.IsDeleted => 1,
        _ => 2
    };
}
