# Open decisions (do not decide these yourself; ask)

- FX rate provider (must cover VND; check limits and price).
- Crash and error reporting tool (scrub amounts, notes and names; no analytics).
- Neon Object Storage: confirm presigned URLs work with the .NET S3 client (fallback: API streams images after a permission check).
- Flutter 3.50 vs 3.47: depends on plugin compatibility (local DB, secure storage, Google sign-in, image picking, contacts).
- Google sign-in on a sideloaded APK (package name and signing fingerprint). Create the release keystore early and back it up.
- Calendar of seasonal effects (which dates trigger snow, coins, blossom) and whether the server provides it.
- Whether editing or deleting a transfer should also offer to apply to its transfer-fee expense.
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
- Categories apply to all wallets by default. A custom category can select individual wallets through owned, soft-deletable `category_wallets` rows. Only one live assignment per pair is allowed. A parent must be a visible root of the same type. PostgreSQL checks the parent owner and depth because a shared parent has no owner ID.
- Lend and Repay decrease the wallet balance. Borrow and Collect increase it. The income and expense API keeps its existing contract until debt transactions arrive in package 1.5.
- The outgoing transfer transaction holds the unique reference to the incoming transaction and the optional destination-per-source rate as `numeric(28,16)`. This allows both rows to be inserted without a circular dependency. The transfer-fee decision remains open.
- Existing report exclusions count as manual overrides because the prototype defaulted to inclusion. Event, participant and transfer references include the transaction owner and survive soft deletion.

## System category catalog

- Seed 69 expense, nine income and four debt categories. System categories apply to every wallet and are locked. Expense child keys begin with their parent key. The seeder resolves those keys to row IDs and adds missing categories after the hierarchy migration. Existing system keys, row IDs and transaction references are preserved.
- The approved Vietnamese mappings are Tiền chuyển đi (`expense.sent_money`), Rút tiền (`expense.withdraw`), Lỗ (`expense.lost`), Các chi phí Khác (`expense.other`), Tiền chuyển đến (`income.received_money`), Gửi tiền (`income.deposit`), Lời (`income.profit`) and Thu nhập khác (`income.other`). Rửa Xe maps to `expense.transport.vehicle_wash`, Thuê nhà to `expense.bills_and_utilities.house_rental` and Làm Thêm to `income.side_work`.
- Restoring the earlier root-only constraint after seeding fails while shared child rows exist. This preserves category IDs, hierarchy and transaction references during an attempted downgrade.

## M1 package 1.3 — Wallets and icon packs

- Email verification and first-time Google signup create a Regular wallet named “Leather Wallet” in the new account’s base currency with the `basic.wallet` icon. It starts at zero with no opening transaction. Existing accounts are unchanged. Signing in or linking Google never recreates a deleted wallet.
- The browser supplies a signed opening balance in integer minor units and the local date. The Credit form accepts a nonnegative amount owed and negates it for the API. A single save creates the wallet and, for nonzero amounts, a report-excluded transaction named “Opening balance” in income Other for positive balances or expense Other for negative balances. Subsequent edits use the ordinary transaction flow.
- Credit owed is the greater of zero and the negative balance. Available credit is the optional limit plus the signed balance, even below zero or above the limit. Both use the balance through the requested date.
- Archive is reversible. Archived wallets remain in all-wallet totals and history, including reports. Pickers omit them. Existing transactions can be edited in place, but new entries and moves into archived wallets require unarchiving. The wallet list keeps row selection and adds a separate edit action.
- Wallet, category and event icons come from the shared local catalog. System category keys select fixed icons. Basic, System categories, Vietnam banks and E-wallets are free for every account. Brand logos stay outside paid packs. Earlier grants and revocations for these default packs have no effect. Locked groups show a lock and allow preview. The API checks every new selection. Revoking a pack preserves existing selections until changed. The files are public assets and pack access controls selection.
- Catalog avatars render full-color illustrations directly on 40 px or compact 32 px circles. The design tokens supply pastel backgrounds for illustrations and a white background for bank and e-wallet marks. Report charts retain the stronger category colors. Stored icon keys and pack membership stay stable across artwork changes.
- The server manages grants separately from synced domain data. Each account and pack pair has one row with a source, grant time and optional revocation time. The operator command makes manual grants. Future purchases can use the same model. Payment processing and an administration UI remain out of scope.

## M1 package 1.4 — Categories

- Category management requests `includeDebt=true` to show the four locked debt categories. The default list and transaction entry remain limited to income and expense until package 1.5.
- Each category has its own wallet selection, independent of its parent. A null `walletIds` means all wallets. A nonempty list selects specific wallets. A name-only update preserves the existing settings. Changing assignments preserves history and allows in-place edits. New entries and wallet or category changes must use an applicable category.
- Deleting an unused custom parent promotes its children to roots. Merge moves only the source category’s direct live transactions, including those hidden by wallet deletion. The source and its children stay in place. A destination may be custom or system, must have the same type and must cover every affected wallet. Otherwise the whole merge is rejected.
- Parent and merge pickers and confirmations use the existing web sheets. Confirmations show counts and affected wallets. A hidden wallet uses a generic label.
