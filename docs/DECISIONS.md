# Open decisions (do not decide these yourself; ask)

- Hosting for the API and web, domain, email provider (verification, reset, invites later).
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
- Past periods use full calendar boundaries. Current days, weeks, months, quarters and years end at tomorrow's local midnight. M0 exposes months and Future. Future starts tomorrow with no end date and defaults new entries to tomorrow. Only Future shows the projected balance. The wallet list and all regular tabs show the balance through today.
- The tab stores the bearer ticket with its original expiry, the active wallet or reporting currency, the selected period and the last entry wallet in session storage. Sign-out, expiry and an authenticated 401 clear the session. Reloading fetches financial records from the API.
- The web generator reads the shared OpenAPI contract and emits typed Angular HTTP methods. A lossless JSON parser keeps integer minor units as `bigint` even beyond the JavaScript safe integer range. Wallet totals stay separate by currency. Transaction day totals include all visible entries, while report totals come from the API.
- Playwright runs the web app and API on separate loopback ports against a newly migrated, disposable local PostgreSQL database. The four reference screens use the shared design tokens and a locally bundled Inter font.
