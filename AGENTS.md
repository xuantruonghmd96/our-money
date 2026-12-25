# AGENTS.md — Our Money (family expense manager)

## Task context

Read this file first, then open the sections and files relevant to the task.

- For milestone or package work, start at the relevant section of [PLAN.md](docs/PLAN.md). Read related sections when checking dependencies or exit criteria.
- For UI work, use the screen table in [DESIGN.md](docs/DESIGN.md) to find the relevant mockups and read the design rules that apply. Use the [gallery](design/index.html) when you need to compare screens.
- To locate code and tests, use focused Graphify queries when `graphify-out/graph.json` is available and current. Use `rg` when the graph is unavailable, stale, or missing the relevant code. Verify findings in the source and tests.

If this file and `PLAN.md` disagree, ask before choosing. Check [DECISIONS.md](docs/DECISIONS.md) for decisions relevant to the task. Ask about open items and record agreed decisions there.

## Scope
- Current target is **V1**: every personal feature, an offline-first Android app with sync, and the web app.
- **Do not build** V2 (import/export) or V3 (family sharing: groups, invites, share links, roles). Keep the code ready for them (owner column on domain objects, one "what can this user see" filter, versioned API) but add no sharing, group, import or export code.
- Also out of V1: iOS app, Apple sign-in, push notifications, recurring transactions, bank/SMS sync, receipt OCR, CSV import/export, budget rollover, trash/restore, real-time sync, app lock, widgets, category archive.
- Work one milestone at a time (M0 to M4 in PLAN.md). Do not start the next one until the current exit criteria hold. For anything larger than a small change, write a short plan first (files, schema, endpoints, tests) and wait for approval.
- No time estimates in any document you write.

## Stack (pin exact versions in the repo; check current docs for any library instead of relying on memory)
- Server: ASP.NET Core on .NET 10 LTS, EF Core 10 with Npgsql, PostgreSQL 18 on Neon (Singapore), Neon Object Storage (S3 API) for photos and the APK.
- Mobile: Flutter 3.50 (fall back to 3.47 if key plugins lag), Android only in V1, local SQLite (Drift), offline-first.
- Web: Angular 22, online-first, designed for a portrait mobile display (also responsive).
- Monorepo: /backend, /web, /mobile, /shared (OpenAPI contract and report test fixtures), /docs, /design.
- API is contract-first: an OpenAPI document generates the typed clients for Angular and Dart.
- UI languages: English and Vietnamese. No hard-coded UI strings; system categories are stored as keys and translated on the client.

## Data conventions (every synced table)
- Client-generated UUIDv7 primary keys, `client_updated_at`, `updated_at` set by a DB trigger on insert and update (`clock_timestamp()`), soft-delete marker that keeps all fields, owner id on domain rows.
- Money is an integer in the currency's minor unit (VND has 0 decimals). Never use floats. FX rates are high-precision decimals.
- A transaction stores the UTC instant plus the local date it was entered under; reports group by that local date.
- All mutations go through application services (one write path). Domain queries use one access filter. Until V3, signed-in users can read their own rows and shared system categories.

## Domain rules
- Wallet: Regular or Credit; type and currency are fixed after creation; negative balance allowed with no warning; Credit has an optional limit and shows amount owed and available credit; wallets can be archived. The opening balance is an ordinary transaction in the system "Other" category (income if positive, expense for a credit amount owed) with note "Opening balance" and the report flag excluded.
- Category: type expense, income or debt; two levels; children only under expense or income; assignable to chosen wallets or all wallets; system category definitions are seeded and locked (name, type, icon, parent and deletion). Each user can set wallet assignments and hide any category from new transaction creation. Keep hidden categories in management, existing entries and reports. Automatic entries such as opening balances use their designated system category regardless of these preferences. Expense: Sent money, Withdraw, Lost, Other. Income: Received money, Deposit, Profit, Other. Debt: Lend, Collect, Borrow, Repay. No custom debt categories. A transaction's category is mandatory. No category archive. A category with live transactions cannot be deleted (offer merge). Deleting a parent promotes its children. Users may merge their own transactions between system or custom categories of the same income or expense type. The source stays. Never merge debt categories.
- Transaction: positive amount; direction comes from the category type; note; up to 5 photos; optional event and participant; a include/exclude-in-report flag (default excluded for debt and transfers; re-applied when the category changes unless the user toggled it).
- Transfer: two paired transactions (Sent money / Received money); cross-currency needs both amounts typed and stores the rate; default notes "Transfer to <wallet>" and "Transfer from <wallet>". Edit, delete or flag change asks whether to apply to the paired transaction. Optional transfer fee: a separate expense in system "Other" on the sending wallet with note "Transfer fee from <A> to <B>".
- Edit balance: user enters the new balance; the app records the difference as an income or expense in "Other", report flag excluded, note "Balance adjustment".
- Debt: participant optional (empty shows "Someone"); per-person balances derive from all debt transactions regardless of the report flag.
- Delete is soft everywhere. Deleting a wallet hides its transactions with a read-time filter (no cascade). Confirmations show counts and affected wallets. Account deletion is the one hard purge (14-day grace).
- Budgets: amount in the account currency; period weekly, monthly, yearly or custom range; repeatable (not for custom); one or more categories (each includes its children) or all expense categories; one wallet or all; counts only expense transactions flagged to include; no rollover. States: normal below 80%, warning 80-99%, over from 100%. Optional name.
- Events: name, icon, optional date range, note. Participants: name, optional avatar. Participants are created inside the add-transaction picker (type a new name, choose an existing one, or pick from contacts, which needs the contacts read permission). Picker order: existing participants newest first, then contact names that are not already participants; both filter while typing.
- Reports: periods day, week, month, quarter, year, custom range, all. Totals in the user's base currency at the latest cached rate, labeled with the rate date; a missing rate excludes that currency with a note. Debt is shown separately, never in inflow/outflow.
- FX: the server fetches rates daily; apps get them through sync.

## Sync rules
- Push first, then pull. Push sends everything in one request; the server orders parents before children, commits in small chunks and returns a result per record. Last write wins by `client_updated_at` (clamped to server time; a tie keeps the existing row).
- Pull returns rows with `updated_at` >= cursor minus a configurable window (default 5 seconds), all entity types, gzip, no pagination. The cursor is the maximum `updated_at` returned and stays unchanged when nothing comes back.
- The client overwrites local rows with server data except rows with unsynced local changes.
- A rejected record is reported to the user (amount, date, wallet, reason). There is no retry list. A Full resync button lives under Account.

## Auth
- Identity accounts use `User.Id` and have no `OwnerId` or owner filter. The `Live` filter hides deleted accounts. Scope profile queries explicitly to the authenticated user's ID.
- Email and password (verification email, reset by email) and Google sign-in (basic scopes only; verify the ID token on the server). Link accounts by verified email. Validate ES256 access JWTs without a session lookup (default 30 minutes, configurable). Rotate opaque refresh tokens with a sliding 30-day lifetime. Purge server-only refresh sessions expired or revoked for at least seven days each Monday at 02:00 UTC. The first sign-in needs internet; the Android app then works offline indefinitely. Logout warns about unsynced changes, then wipes the local database.

## Photos
- Client resizes (about 1600 px, quality about 80), up to 5 per transaction, separate upload queue after sync. Server re-encodes, strips EXIF/GPS, makes a thumbnail. Private bucket; photo files are deleted 30 days after the transaction, attachment or wallet is soft-deleted. The custom theme background image is also uploaded (one per user).

## Design rules
- Follow design/screens and docs/DESIGN.md exactly for layout, spacing and tokens; the sample data in mockups is placeholder.
- Three themes (Light, Dark, Image) must work on every screen; use tokens from design/tokens.css, never hard-coded colors. Do not rely on color alone for meaning. WCAG AA contrast.
- One Effects switch in Settings (off by default): the app enables one seasonal animation; respect reduce motion.

## Quality bar
- Backend: unit tests for rules and integration tests on real PostgreSQL (Testcontainers). Shared report fixtures in /shared run against server, mobile and web. Sync tests simulate offline, conflicts, tombstones, clock skew and interrupted pushes. Every bug in balances, sync or permissions gets a regression test first.
- Before finishing a task, run lint, build, and tests for Backend, Web, and Android using the commands below, even when the change touches only one project. Fix failures caused by the change and rerun the affected checks. If a check is blocked, report the exact check and blocker in the final handoff.
- Use the pinned SDKs and Playwright's bundled Chromium for the completion run. Run both web E2E suites. Use real PostgreSQL with a disposable database for backend integration and live browser tests, and build the Android debug APK.
- The user runs and reviews GitHub Actions. Report local check results in the task handoff.
- Keep changes small.
- Only the user may stage or commit changes on any branch. Never run `git add`, `git commit`, or equivalent operations. Leave the staging area untouched.
- Never commit secrets (Neon connection strings, keys). Use environment variables and a git-ignored .env; Google client IDs are not secrets.
- Do not guess open items: see docs/DECISIONS.md and ask.

## Commands
Run each row from the named directory. See [README.md](README.md) for SDK pins and setup.

| Directory | Install | Run | Lint | Build | Test |
| --- | --- | --- | --- | --- | --- |
| `backend/` | `dotnet restore --locked-mode` | `dotnet run --project src/OurMoney.Api -- --urls http://localhost:5080` | `dotnet format --verify-no-changes --no-restore` | `dotnet build -c Release --no-restore` | `dotnet test -c Release --no-build` |
| `web/` | `npm ci` | `npm start` | `npm run lint` | `npm run build` | `npm test`, `npm run test:e2e`, and `npm run test:e2e:live` |
| `mobile/` | `flutter pub get --enforce-lockfile` | `flutter run` | `dart format --output=none --set-exit-if-changed lib test tool` and `flutter analyze --no-pub` | `flutter build apk --debug --no-pub` | `flutter test --no-pub` |

Build the backend before using `--no-build`. See [Run the browser tests](README.md#run-the-browser-tests) for Chromium, PostgreSQL, and EF tool setup.
