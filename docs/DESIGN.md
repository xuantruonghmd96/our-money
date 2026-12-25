# Design guide

Source of truth: the screens in design/screens/ (open design/index.html for a gallery) and the tokens in design/tokens.css. The mockups use placeholder sample data (VND amounts, names). Amounts and totals are illustrative.

The gallery shows the current web screens alongside labeled Android and later-milestone previews. Web reference screens show the controls available in Angular.

## Language
Mobile-first and responsive; modern, minimal, functional; simple and intuitive navigation; smooth and meaningful motion; subtle separation (spacing, tone and hairlines instead of heavy borders or shadows); strong typography hierarchy; restrained accent colors. Mobile app is offline-first; the web app is online-first and designed for portrait mobile.

## Foundations
- Font: Inter (400, 500, 600) with a system fallback. Amounts use tabular numbers.
- Sizes: screen title 28/600, sheet title 20/600, body 16, secondary 13, tab labels 13 uppercase with 0.4px tracking, big amounts 30-40/600.
- Spacing: 8, 12, 16, 20 px. Radius: 12 (controls), 14-16 (cards, buttons), full for avatars and the add button.
- The bottom bar sits flush with the bottom edge. Its control area is at least 56 px on web and 56 dp on Android, with four tabs (Transactions, Budget, Debt, Account) and a 56 px/dp round add button raised 8 px/dp in the middle. Tab targets are at least 48 px/dp high. The bar background covers the bottom safe area while its controls sit above it.
- Rows: 56-64 px high, 40 px circular avatars (32 px compact) with full-color illustrations on pastel backgrounds or original brand logos on white, hairline dividers, 8 px gray bands between sections.
- Color cues: inflow blue, outflow red, accent green for actions. Also use signs or words so color is never the only cue.
- Themes: see tokens. Light, Dark, Image (uploaded blurred picture under a soft dark scrim, white text, faint glass panels). Image blur level and the image sync with the account.

## Behaviors
- The bottom bar stays in view on main tabs while their content scrolls. The active tab uses accent color and semibold text. In M0 the tabs are Transactions, Wallets, Report and Account. In V1 they are Transactions, Budget, Debt and Account. Sign-in, full-screen forms and detail screens use their own layouts.
- The active bottom tab serves as the visible screen title. Main tab headings are available to screen readers.
- Wallets, Categories and Events keep the top bar visible while scrolling. A circular Add button sits at the top right, except on the Debt tab of Categories.
- Wallets opens from Account on the balance summary. From Transactions or Report, the wallet selector opens the same Wallets screen with All wallets at the top, one choice per currency. Selecting a wallet or going back returns to the originating screen. In M0, the Report tab opens on the period strip.
- Transactions, Report and Budget keep the toolbar, balance and period strip visible while the content below scrolls. The Report summary starts directly below the strip without a gap.
- Transactions screen shows one period at a time (day, week, month, quarter, year, date range, all). Swipe left/right moves to the previous/next period. The strip shows previous, current and next (This month reads "THIS MONTH", previous "LAST MONTH", earlier ones like 09/2026, the one tab to the right "FUTURE"). A floating icon-only button jumps back to the current period when far from it. The active period has no dropdown arrow.
- Pull down on the transactions screen to sync. No sync button.
- The inflow/outflow/net summary has a "View report" link next to the net value and opens the report.
- The Transactions and Report summaries are shown in the [report summary mockups and plan](REPORTS-SUMMARY-PLAN.md).
- Transactions puts Search 8 px to the left of the centered wallet selector. Report uses the left slot for Back where applicable. Both screens put a calendar button labeled Select period immediately before More options. The period picker opens below the calendar button. More options contains Edit balance and Transfer money.
- The Report donut connects each slice to its category icon and percentage. Tapping an icon or a category row opens its child breakdown or a bar chart for a category without children. The category views use the selected wallet and period.
- Bar charts show values on the left and a horizontal gridline at each level. Monthly charts group the Monthly average label and amount. The Year chart fits all twelve monthly columns in portrait view. Quarter and Year initially select the highest month and show its full name beside its exact amount below the chart.
- Add transaction types: Expense, Income, Debt. Transfers start from the wallet menu and use the same form style.
- Destructive actions confirm and show counts and affected wallets.
- Language is a dropdown in Settings. Effects is one switch whose sub line names the current seasonal effect.

## Screens
| Screen | File | Milestone |
|---|---|---|
| Transactions · month | design/screens/Main.html | M1 |
| Transactions · far period | design/screens/TransactionsFar.html | M1 |
| Add transaction | design/screens/AddTransaction.html | M1 |
| Add transaction · photos preview | design/screens/AddTransaction.html#photos | M3 |
| Transactions · menu | design/screens/TransactionsMenu.html | M1 |
| Transfer money | design/screens/TransferMoney.html | M1 |
| Edit balance | design/screens/EditBalance.html | M1 |
| Period picker | design/screens/PeriodSheet.html | M1 |
| Wallets | design/screens/WalletsList.html | M1 |
| Add wallet | design/screens/WalletForm.html | M1 |
| Categories | design/screens/CategoriesList.html | M1 |
| Categories · reorder preview | design/screens/CategoriesList.html?reorder | M1 |
| Transaction category picker preview | design/screens/AddTransaction.html?picker | M1 |
| Add category | design/screens/CategoryForm.html | M1 |
| Account · prototype | design/screens/AccountM0.html | M0 |
| Account | design/screens/Account.html | M1 |
| Edit wallet | design/screens/EditWallet.html | M1 |
| Edit category | design/screens/EditCategory.html | M1 |
| Category · wallets | design/screens/CategoryWallets.html | M1 |
| Debt | design/screens/DebtList.html | M1 |
| Debt · person | design/screens/DebtPerson.html | M1 |
| Budget | design/screens/BudgetList.html | M3 |
| Add budget | design/screens/AddBudget.html | M3 |
| Budget · detail | design/screens/BudgetDetail.html | M3 |
| Budget · finished | design/screens/BudgetFinished.html | M3 |
| Events | design/screens/EventsList.html | M1 |
| Add event | design/screens/EventForm.html | M1 |
| Participants | design/screens/ParticipantsList.html | M1 |
| Participant picker · web | design/screens/ParticipantWeb.html | M1 |
| Participant picker · Android without contacts access | design/screens/ParticipantForm.html | M2 |
| Participant picker · Android contacts | design/screens/ParticipantContacts.html | M2 |
| Participant picker · Android typing | design/screens/ParticipantFilter.html | M2 |
| Settings | design/screens/Settings.html | M1 |
| Settings · effects and language preview | design/screens/SettingsM4.html | M4 |
| Settings · theme | design/screens/Theme.html | M4 |
| Report | design/screens/Report.html | M1 |
| Transactions · month · dark | design/screens/MainDark.html | M4 |
| Transactions · month · image | design/screens/MainImage.html | M4 |
| Report · dark | design/screens/ReportDark.html | M4 |
| Report · image | design/screens/ReportImage.html | M4 |

## Not designed yet
Sign up and login, email verification and reset, base currency picker, week-start choice, wallet picker, budget category picker, edit versions of events, rename/delete participant, dark and image versions of most screens, disabled Effects state, empty/error/offline states, Vietnamese long-label pass. Ask before inventing these; follow the closest existing screen.
