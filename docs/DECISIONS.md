# Open decisions (do not decide these yourself; ask)

- FX rate provider (must cover VND; check limits and price).
- Crash and error reporting tool (scrub amounts, notes and names; no analytics).
- Neon Object Storage: confirm presigned URLs work with the .NET S3 client (fallback: API streams images after a permission check).
- Flutter 3.50 vs 3.47: depends on plugin compatibility (local DB, secure storage, Google sign-in, image picking, contacts).
- Google sign-in on a sideloaded APK (package name and signing fingerprint). Create the release keystore early and back it up.
- Calendar of seasonal effects (which dates trigger snow, coins, blossom) and whether the server provides it.
- Backup and restore plan for Neon.
- V2 import/export formats (not needed for V1).

## M0 scaffolding decisions

- Use `backend/` for the ASP.NET Core solution. The repository owner chose this path.
- Pin Flutter 3.50.0 for the Android shell. Keep the plugin compatibility decision open for M2. The generated `com.example.our_money` application ID is temporary.
- Use the project-local Angular CLI 22.3.1 and Angular 22.3.3. The original CLI 22.1.8 dependency tree raised npm audit findings.
- Keep both `.env` and `.env.example` local. The root README contains the reproducible example for fresh clones.
- Run three independent pull request jobs in GitHub Actions. Use the CodeRabbit GitHub App for advisory feedback, with automatic approval disabled and no API key in CI.

## M0 Foundation

- Npgsql generates UUIDv7 keys when EF Core starts tracking new rows without IDs. Sign-up uses the sign-up time for `client_updated_at`. Synced clients supply their own UUIDv7 IDs and timestamps, which EF preserves. PostgreSQL checks the ID version and sets `updated_at` on every insert and update.
- `IBaseRow` covers the ID, timestamps and soft deletion. An account's `User.Id` already identifies the owner of its domain rows, so the account has no `owner_id` column. `OwnedRow` adds a nullable `OwnerId` for domain data. By default, `ConfigureOwnedRow` requires an owner in PostgreSQL and limits reads to that account. Only entities configured with `allowSystemRows: true` can store ownerless rows and expose them to authenticated users.
- Categories are the only entity that currently allows system rows. All authenticated users can read the same eight locked income and expense categories. Each has a null `owner_id` and a globally unique translation key. Custom categories require an owner and a name. EF's synchronous and asynchronous seeding hooks insert missing keys during database initialization, independently of sign-up.
- Transactions reference categories by ID. EF checks the selected categories through the visibility filter on save. PostgreSQL triggers protect the shared rows and enforce category ownership for direct writes. Wallet references remain owner-scoped composite foreign keys. EF filters hide deleted rows and transactions in deleted wallets.
- A live transaction blocks category deletion even when its wallet is hidden. PostgreSQL enforces this across concurrent saves with a second foreign key to `categories (id, is_deleted)`. The generated transaction column requires `false` for live rows and becomes `NULL` on soft deletion, leaving the original category ID reference intact.
- Use ASP.NET Core controllers with `[ApiController]` and separate sign-up and login request models. Data annotations produce field-level validation errors. Email matching trims surrounding whitespace and ignores case. Sign-up accepts passwords of 6 to 128 Unicode code points.
- Use ASP.NET Core Identity's `UserManager`, `SignInManager` and built-in EF Core user-only store. Email is the username. The `users` table has only the `Live` query filter so Identity can find accounts before sign-in. Profile queries must explicitly match the authenticated user's ID. Identity manages password hashes and upgrades. Login uses the account returned by `FindByEmailAsync` when `CheckPasswordSignInAsync` succeeds.
- The bearer response uses Identity's principal and ASP.NET Core Data Protection to issue a 15-minute access token. Refresh tokens wait until M1.
- Apply EF Core migrations explicitly when running the API directly. The Render Docker image runs an EF Core migration bundle before starting the API and uses Development to serve Swagger UI. A follow-up migration installs the PostgreSQL triggers and live-category constraint before EF runs the seeder, including on databases that recorded the initial migration before seeding failed. Integration tests apply the same migrations to a disposable PostgreSQL 18 database through Testcontainers or a local server.
- The Development profile defaults to `our_money` on `localhost:5432` with the OS username. Integration tests run in Testing and can opt into local PostgreSQL through `OUR_MONEY_TEST_POSTGRES` or a git-ignored `.env.runsettings` file.

## M0 Core API

- The API assigns ownership and transaction audit fields from the signed-in account and sets `client_updated_at` at write time for the online prototype. Each authenticated request checks that the account is still live. EF checks the deletion marker on writes to detect concurrent soft deletion.
- Regular wallets start at zero. Only names are editable on wallets and custom categories. Category type determines the sign of a positive transaction amount. Wallet reads return the balance through the inclusive `asOf` date and an all-time projected balance. Both count report-excluded transactions. The browser sends its local date and the API defaults to the UTC date when omitted. Sums use exact integer minor units with a wider accumulator than the stored 64-bit amounts.
- `GET /api/v1/transactions` and `GET /api/v1/reports` share optional `from` and `to` timestamps at local midnight. The API keeps each timestamp's supplied offset to compare the recorded `localDate` against the inclusive start and exclusive end. Missing bounds are open. A report counts included transactions in the selected currency and lists omitted currencies. A single-wallet report uses that wallet's currency. Exchange rates wait until M3.
- Serve Swagger UI and the bundled `shared/openapi/our-money.yaml` contract in Development only. Swagger UI uses the same contract as client generation.

## M0 Web UI

- Angular uses standalone components, a signed-in route group, typed reactive forms, and signals for the active wallet, month and server data. Login, sign-up, wallet creation and selection dialogs follow the approved light-theme forms. The bottom bar uses Wallets and Report in the two slots reserved for Budget and Debt in later milestones.
- The signed-in shell displays one bottom bar on main tab routes. Account has its own route with the signed-in email and Sign out. The center action opens Add wallet until the first wallet exists, then opens Add transaction from every main tab.
- Transactions and Report share the same selection. Swiping right on the content selects the previous period. Swiping left selects the next period, ending at Future. Scrolling the tab strip and using arrow keys browse without fetching. Tapping a tab or pressing Enter selects it.
- The swipe area spans the space between the period strip and bottom navigation, including blank space and loading states. During a drag, the list follows the finger and the strip moves one label per screen width, without fading. The underline stays centered while the labels move. Scrolling the strip directly keeps the underline on the selected period. A short or canceled drag returns both to their starting positions. A completed swipe selects one period on release. Jumping to this month uses a fade.
- Main tabs fade in with a slight upward movement. Sheets slide vertically and their backdrops fade. Report type changes crossfade the chart and category list in browsers with view transitions. These transitions follow the system reduced-motion preference independently of seasonal effects.
- Past periods use full calendar boundaries. Current days, weeks, months, quarters and years end at tomorrow's local midnight. M0 exposes months and Future. Future starts tomorrow with no end date and defaults new entries to tomorrow. Only Future shows the projected balance. The wallet list and all regular tabs show the balance through today.
- The tab stores the bearer ticket with its original expiry, the active wallet or reporting currency, the selected period and the last entry wallet in session storage. Sign-out, expiry and an authenticated 401 clear the session. Reloading fetches financial records from the API.
- The web generator reads the shared OpenAPI contract and emits typed Angular HTTP methods. A lossless JSON parser keeps integer minor units as `bigint` even beyond the JavaScript safe integer range. Wallet totals stay separate by currency. Transaction day totals include all visible entries, while report totals come from the API.
- Playwright runs the web app and API on separate loopback ports against a newly migrated, disposable local PostgreSQL database. The four reference screens use the shared design tokens and a locally bundled Inter font.

## M1 package 1.1 — Authentication

- The production web origin is `https://our-money-rosy.vercel.app`. Vercel proxies `/api` to the Render service at `https://our-money-2hty.onrender.com`. Both hosts deploy from `develop`. Use the web origin for email links and Google sign-in.
- The Cloudflare web cutover uses `https://om.ap.vn` as the web origin. The Worker serves the Angular build and proxies `/api` to `API_ORIGIN` in `web/wrangler.jsonc`. The browser keeps API requests and the refresh cookie on the web origin. The upstream is Render until a VPS serves `https://api.om.ap.vn`, then the Worker can switch upstreams by changing `API_ORIGIN`.
- For the myASP.NET trial, run `Migrate myASP.NET database` manually before `Deploy API to myASP.NET` using the same revision. Set the `MYASP_DB_CONNECTION_STRING` repository secret to the PostgreSQL database configured for `site1`.
- Send authentication mail from `noreply@om.ap.vn` after DNS verification. The default delivery method is Resend over HTTPS. Deployments can select authenticated SMTP with mandatory TLS, including Resend on port 2587. Use a separate password for other SMTP hosts. A failed send returns an error without retrying through a second transport, since the first provider might already have accepted it. Development and tests can capture messages in a private directory.
- Email signup accepts only an address. A purpose-specific ASP.NET Core Data Protection token carries the address for one hour. No pending account or password is stored. Links use the configured web origin and carry credentials in the URL fragment. Preview checks the proof before asking for a password. Submission checks again, creates the confirmed account and signs it in. Repeated requests are safe. The unique normalized email and confirmation state prevent duplicate accounts and reuse.
- For an unverified M0 account, the mailbox owner sets a new password and confirms in one Identity update, preserving the user ID and data. Password login requires confirmation. Password reset uses a separate one-hour Identity token. Google-only users have no password hash.
- Google Identity Services uses basic sign-in only. The API validates the ID token against the configured web client ID and uses the Google subject as the permanent login key. Both emails must be verified before linking an existing account. Following [Google's verification guidance](https://developers.google.com/identity/gsi/web/guides/verify-google-id-token), a first-time Google login with a third-party address outside Gmail and Workspace also requires an emailed proof bound to the subject and email for 30 minutes.
- Registration defaults to enabled. Closing it blocks new password and Google accounts. Existing users can still sign in, verify, link and recover their accounts. Each authentication POST allows 10 requests per remote IP per minute per API instance by default.
- The API issues ES256 JWTs with a default lifetime of 30 minutes, configured by `Auth__AccessTokenMinutes`. The client keeps the JWT in memory and only an account ID in local storage. Validation checks the signature, issuer, audience, lifetime and account ID without a database lookup. The JWT subject identifies the owner for domain queries. Logout, reset and soft deletion leave issued access tokens valid through expiry plus up to 30 seconds of skew. Use separate signing keys per environment. A key ID derived from the public key supports a previous verification key during rotation.
- Store only a hash of the opaque refresh credential and rotate it with a rolling 30-day lifetime in a Secure, HttpOnly, SameSite=Strict cookie. Cap pre-upgrade sessions at 30 days from migration. Logout revokes the current refresh session. Password reset changes the security stamp and revokes all refresh sessions in the same transaction. Refresh requires an active, confirmed account and a matching stamp.
- Server-only refresh sessions are permanently removed each Monday at 02:00 UTC if expired or revoked for at least seven days. Process batches of 1,000 and reapply the most recent scheduled cutoff on startup to cover missed runs without deleting newer rows early. This exception to soft deletion applies only to server authentication state.
- The approved M0 sign-in layout, shared tokens and custom controls cover the missing verification and recovery designs. Public sign-in settings come from `GET /api/v1/auth/options` so client and server use the same Google client ID and registration switch.

## M1 package 1.2 — Core data model

- Account defaults are VND, Monday and English, matching the web defaults and Settings design. Weekdays use `DayOfWeek` numbering with Sunday as zero. Wallets and categories may omit an icon to preserve existing rows. Icons and participant avatars use text identifiers.
- Categories apply to all wallets by default. A category can select individual wallets through owned, soft-deletable `category_wallets` rows. Only one live assignment per pair is allowed. A parent must be a visible root of the same type. PostgreSQL checks the parent owner and depth because a shared parent has no owner ID.
- Lend and Repay decrease the wallet balance. Borrow and Collect increase it. The income and expense API keeps its existing contract until debt transactions arrive in package 1.5.
- The outgoing transfer transaction holds the unique reference to the incoming transaction and the optional destination-per-source rate as `numeric(28,16)`. This allows both rows to be inserted without a circular dependency. See package 1.5 for transfer fees.
- Existing report exclusions count as manual overrides because the prototype defaulted to inclusion. Event, participant and transfer references include the transaction owner and survive soft deletion.

## System category catalog

- Seed 69 expense, nine income and four debt categories. System definitions are locked and apply to every wallet by default. Expense child keys begin with their parent key. The seeder resolves those keys to row IDs and adds missing categories after the hierarchy migration. Existing system keys, row IDs and transaction references are preserved.
- The approved Vietnamese mappings are Tiền chuyển đi (`expense.sent_money`), Rút tiền (`expense.withdraw`), Lỗ (`expense.lost`), Các chi phí Khác (`expense.other`), Tiền chuyển đến (`income.received_money`), Gửi tiền (`income.deposit`), Lời (`income.profit`) and Thu nhập khác (`income.other`). Rửa Xe maps to `expense.transport.vehicle_wash`, Thuê nhà to `expense.bills_and_utilities.house_rental` and Làm Thêm to `income.side_work`.
- Restoring the earlier root-only constraint after seeding fails while shared child rows exist. This preserves category IDs, hierarchy and transaction references during an attempted downgrade.

## M1 package 1.3 — Wallets and icon packs

- Email verification and first-time Google signup create a Regular wallet named “Leather Wallet” in the new account’s base currency with the `basic.wallet` icon. It starts at zero with no opening transaction. Existing accounts are unchanged. Signing in or linking Google never recreates a deleted wallet.
- The browser supplies a signed opening balance in integer minor units and the local date. The Credit form accepts a nonnegative amount owed and negates it for the API. A single save creates the wallet and, for nonzero amounts, a report-excluded transaction named “Opening balance” in income Other for positive balances or expense Other for negative balances. Subsequent edits use the ordinary transaction flow.
- Credit owed is the greater of zero and the negative balance. Available credit is the optional limit plus the signed balance, even below zero or above the limit. Both use the balance through the requested date.
- Archive is reversible. Archived wallets remain eligible for all-wallet totals and history, including reports. Pickers omit them. Existing transactions can be edited in place, but new entries and moves into archived wallets require unarchiving. The wallet list keeps row selection and adds a separate edit action.
- Exclude from Total defaults to off for existing and new Regular and Credit wallets. It removes the wallet’s balance and activity from All wallets in Transactions and Report and from the Wallets total. A transfer leg or fee follows its own wallet. Direct selection shows the wallet’s records and balances, and the standalone Debt and Events screens use their usual scopes. If every wallet is excluded, All wallets offers a zero balance in the base currency. M2 carries the wallet setting through offline storage and sync.
- The Wallets screen groups wallets under Include in Total and Exclude from Total. Each populated group shows its active wallets first and has a collapsible Archived wallets list when it contains archived wallets.
- Wallet, category and event icons come from the shared local catalog. System category keys select fixed icons. Basic, System categories, Vietnam banks and E-wallets are free for every account. Brand logos stay outside paid packs. Earlier grants and revocations for these default packs have no effect. Locked groups show a lock and allow preview. The API checks every new selection. Revoking a pack preserves existing selections until changed. The files are public assets and pack access controls selection.
- Catalog avatars render full-color illustrations directly on 40 px or compact 32 px circles. Each SVG includes its own pastel background and contrasting outline from the design tokens, shared across themes and wallet badges. Report charts use the category color roles. Stored icon keys and pack membership stay stable across artwork changes.
- Bank and e-wallet marks render in their original colors on white.
- The icon picker displays artwork in each tile and uses the icon name for search and screen-reader labels.
- The server manages grants separately from synced domain data. Each account and pack pair has one row with a source, grant time and optional revocation time. The operator command makes manual grants. Future purchases can use the same model. Payment processing and an administration UI remain out of scope.

## M1 package 1.4 — Categories

- Category management requests `includeDebt=true` to show the four system debt categories. The default list and transaction entry remain limited to income and expense until package 1.5.
- The shared name, type, icon and parent stay locked. System rows cannot be deleted. Each account can change wallet assignments and visibility for system categories, including debt. The category update endpoint accepts only these settings on shared rows.
- The owner-filtered `user_category_settings` table stores visibility for any category and wallet restrictions for system categories. Private categories keep their existing wallet scope. Both use owner-filtered `category_wallets` for specific wallets. The database permits references to shared categories or the owner’s own categories. Downgrading to the old constraint fails if system assignments still exist.
- “Hide from transaction creation” removes a category from new manual entries only. Management, editing existing transactions, reports and merges retain it. Automatic operations such as opening balances bypass both visibility and wallet selection.
- Each category has its own wallet selection, independent of its parent. A null `walletIds` means all wallets. A nonempty list selects specific wallets. A name-only update preserves the existing settings. Changing assignments preserves history and allows in-place edits. New entries and wallet or category changes must use an applicable category.
- Deleting an unused custom parent promotes its children to roots. An income or expense merge moves only the signed-in user’s direct live transactions from a custom or system source, including those hidden by wallet deletion. Debt categories cannot be merged. The source and its children stay in place. A destination may be custom or system, must have the same type and must cover every affected wallet. Otherwise the whole merge is rejected.
- Parent and merge pickers and confirmations use the existing web sheets. Confirmations show counts and affected wallets. A hidden wallet uses a generic label.

## M1 package 1.5 — Transactions

- Creation saves both transfer sides and the optional fee atomically. The outgoing transaction references the fee through an owner-scoped `transfer_fee_id`. The fee is a regular, report-included expense in Other on the sending wallet. It can be edited or deleted separately. Transfer edits and report changes leave the fee untouched.
- Deleting both sides or the last remaining side soft-deletes the linked fee in the same operation. Deleting one of two live sides keeps the fee. Hiding a wallet does not count as deleting a side. Confirmations include the affected fee and its wallet. Existing unlinked fees stay independent because matching by note, date or amount could delete an unrelated expense.
- The transfer form uses one amount for the same currency and requires both amounts across currencies. The outgoing row stores destination units per source unit, accounting for each currency’s minor units. The API returns the rate as a decimal string to preserve precision.
- Both sides keep their wallets and categories while paired. An edit or deletion requires an explicit choice of one side or both. Editing both copies changed dates, notes and report choices, preserving the different default notes when untouched. For a cross-currency amount edit the user can specify the counterpart amount. A single-sided amount edit changes only that amount and recalculates the stored rate. After deletion the surviving side remains visible and editable on its own.
- Omitting the report flag applies the default on creation or category change unless the user previously overrode it. An explicit flag records a manual choice. Debt and transfers default to excluded. Debt never contributes to income or expense totals. The transaction picker reads existing participants only. Creation and management follow in 1.6.
- Balance adjustments use the balance through the selected local date, including excluded entries. The server rejects a zero difference or a difference that cannot fit a positive 64-bit amount. It saves the difference in the corresponding system Other category with the fixed note “Balance adjustment” and reports excluded.

## M1 package 1.6 — Events and participants

- Soft deletion keeps transaction references, amounts and history. Deleted items disappear from pickers. Transactions omit the deleted event name and show “Someone” for a deleted participant. Confirmation counts cover visible linked transactions and identify their wallets.
- Event totals show the signed net of all visible linked transactions separately in each wallet currency, including debt and report-excluded entries. Event dates describe the event and do not restrict transaction dates.
- Add transaction lists participants newest first. Typing or choosing a contact creates a participant immediately. An exact name match after trimming, Unicode normalization and lowercasing reuses an existing participant. The management list sorts by name.
- Where supported, the browser’s contact picker requests only the chosen contact’s name. Other browsers retain name entry and existing participant selection. Android contacts access stays in M2.
- Event editing reuses the Add event form. Participant rename and deletion use the existing sheets. Event icons and optional participant avatars use the shared catalog.
- Participant initials use one of 30 colored backgrounds assigned by participant ID, with white text in all themes. The Someone icon uses teal. Participant illustrations use their catalog SVG backgrounds.

## M1 package 1.7 — Reports API

- A named `period` uses the signed-in account’s base currency, including when filtered to one wallet. Until M3, `omittedCurrencies` lists other currencies with eligible entries. Requests without `period` keep the web prototype’s explicit reporting currency or single-wallet currency.
- For calendar reports, `anchor` selects the period and the account setting determines the first day of the week. An omitted anchor defaults to the client’s local `asOf` date, which defaults to the UTC date. The current period ends at tomorrow’s midnight. Returned calendar boundaries use zero-offset midnight to represent dates. Custom ranges keep both supplied midnight offsets and use an exclusive upper bound. All time includes future entries. The named Future period starts on the day after asOf and uses the account base currency.
- Category totals use included income and expense transactions grouped by their assigned category. Opening and ending balances count entries with either flag from one database snapshot. Report debt nets all debt activity within the selected period for each person. The Debt screen uses all visible debt entries across all dates regardless of the report flag. Lend and Repay increase the signed amount owed to the user. Borrow and Collect decrease it. Sum positive and negative balances separately after netting each person.
- Missing and deleted participants form one “Someone” balance with null identity fields. The debt list includes settled balances and the most recent debt category and local date for each person. A tie on local date uses the UTC instant, then the transaction ID.

## M1 package 1.8 — Web app

- The main tabs are Transactions, Budget, Debt and Account. Budget stays disabled until M3. Wallets and Settings open from Account. Report opens from the Transactions summary and shares its wallet, period and navigation controls. Search opens on Transactions, immediately to the left of the wallet selector.
- The wallet selector on Transactions and Report opens Wallets with All wallets first, one balance per currency. Account keeps the total balance summary. The period strip navigates within a period type. Select period opens from the calendar button adjacent to More options, which contains Edit balance and Transfer money.
- Settings saves the base currency and first weekday through the reporting API. The browser follows the system light or dark theme until the user chooses a local override. English is the only language available in M1. Image setup, effects and Vietnamese remain in M4. Screens without a mockup use existing sheets, form controls and feedback styles.
- Date ranges include both dates in the picker and use the next local midnight as the exclusive API end. All time and Date range each have one tab. Future stays open-ended. A named Future report for a foreign wallet shows zero base-currency totals and lists the omitted currency if it has relevant activity.
- The Debt tab uses the all-time balances endpoint. A person’s screen filters the existing transaction list by debt type, base currency and live participant. It groups deleted participants with Someone. Shortcuts preselect an eligible wallet and category. Hidden categories and archived wallets remain unavailable for new entries.
- Switching a new transaction to Debt selects Lend when it is visible for the chosen wallet. The category remains editable.
- The Debt screen shows `+` or `−` on nonzero net totals. Individual balances use unsigned amounts with “owes you” or “you owe” labels.
- Repay and Collect prefill the positive outstanding balance in the selected wallet’s currency. The amount is editable for partial payments. The browser passes it in navigation state.

## M1 package 1.9 — Tests and CI

- Keep the three independent pull request jobs. The web job runs Chromium with mocked API responses for browser interactions, error states and layout. Two live journeys run against the local API, temporary inbox and disposable PostgreSQL 18.6 database. They cover the email auth lifecycle and an actual transaction save with balance and report checks after reload. Backend integration tests use Testcontainers for domain rules and account isolation.
- Share calendar boundaries in unit tests and exercise the same multi-currency activity through the API and browser. Seed prerequisites through the API and enter one transaction in the live web form. The API calculates report totals. Android reporting will use the fixtures in M2.

## Transactions and report mockups

- Daily net amounts keep their signs and use the theme’s primary text color. Each transaction amount is unsigned, with its type available to screen readers. The report exclusion status appears beside the participant. A 20 px wallet badge overlaps the lower-right corner of the 40 px category avatar and keeps the wallet name available to assistive technology.
- Non-brand illustrations place identifying details toward the top or left so they stay readable under the wallet badge. Review artwork with the badge at transaction size.
- Debt icons use a hand with a coin for Lend and Collect, and a checked receipt for Borrow and Repay. Up arrows show money leaving the wallet and down arrows show money entering it.
- The Transactions and Report summaries prefix positive net totals with `+` and negative net totals with `−`.
- Transaction amounts use the theme’s inflow blue and outflow red for every category, including debt.
- Report inflow and outflow totals, donut totals and category amounts use the theme’s income blue and expense red. Percentages, net and the separate debt summary use neutral text.

The [approved Transactions and Report design](REPORTS-SUMMARY-PLAN.md) records the calculation and toolbar rules. Crowded donuts label the three largest slices on each side and keep every category available in the list. Long history uses groups of calendar years to keep the bar chart within twelve columns.
