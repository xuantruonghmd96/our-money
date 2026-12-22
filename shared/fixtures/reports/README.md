# Report fixtures

[monthly.json](monthly.json) describes five transactions in one Regular wallet. Resolve `Food` to a custom expense category and the other category labels to seeded system keys. Amounts are integer minor units.

The first transaction falls in the previous UTC month. Its local date puts it in December. The last transaction affects the balance and is excluded from report totals. The backend checks these values after a new login. Angular uses the same fixture for local-date grouping, balances and category breakdowns.
