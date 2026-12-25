# Shared report fixtures

Use integer minor units throughout. Dates are local calendar dates. A range includes `from` and excludes `to`. The expected values are fixed examples shared between implementations.

| Fixture | Inputs and expected results | Consumers |
| --- | --- | --- |
| [monthly.json](monthly.json) | Five transactions in one Regular wallet. Create a custom expense category for `Food` and resolve the remaining categories by system key. The first entry falls in the previous UTC month. The last entry reduces the balance and is excluded from reports. | Backend API, Angular money tests and Android SQLite |
| [calendar.json](calendar.json) | Each row selects a calendar `period` using `anchor`, the local date `asOf` and `weekStartsOn` (Sunday is 0). Compare both date bounds. Only the period containing `asOf` stops at the end of that day. | Backend, Angular and Android calendar unit tests |
| [activity.json](activity.json) | One Regular wallet per currency, a cross-currency transfer with a fee, and entries before, within and after the selected period. Compare current and projected balances, the period report and all-time debts. | Backend API, live Playwright ledger journey mocked Playwright report display, and Android SQLite |

## Replaying the activity fixture

1. Start with zero balances in VND and USD. Each entry names its wallet by currency and its category by system key. Reuse a participant for each distinct name. An absent participant represents Someone.
2. Combine each `localDate` with `localTime` to get the instant. In this case the instant falls on the previous UTC date. Keep the supplied local date for reporting.
3. Create the transfer once with both amounts and the fee. Let the app apply the default report flags. The two sides affect balances and only the fee contributes to expenses.
4. Read balances through `asOf` and projected balances across all dates. Read the named report across all wallets using the base currency. Check `omittedCurrencies` for eligible entries in other currencies.
5. Check the separate report debt totals using all debt entries in the period. For the Debt screen, net every debt entry per person across all dates regardless of the flag. A positive balance means the person owes the user.

The [pull request checks](../../../README.md#run-the-pull-request-checks) run these fixtures. To focus on the activity scenario after building the backend, run `dotnet test -c Release --no-build --filter FullyQualifiedName~SharedActivity` in `backend/` and `npm run test:e2e:live -- ledger.live.spec.ts` in `web/`.
