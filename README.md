# Our Money

Our Money's M0 prototype pairs an Angular web app with an ASP.NET Core API and PostgreSQL. Sign up, create a Regular wallet, record income and expenses, and review monthly totals by category. The Android project is still a scaffold.

| Directory | Contents |
| --- | --- |
| [backend](backend/) | .NET solution, API controllers, EF Core model and tests |
| [web](web/) | Angular app, generated API client, unit and browser tests |
| [mobile](mobile/) | Flutter app, Android project and widget test |
| [shared](shared/) | [OpenAPI contract](shared/openapi/our-money.yaml) and [report fixtures](shared/fixtures/reports/) |
| [docs](docs/) | [Plan](docs/PLAN.md), [design guide](docs/DESIGN.md) and [decisions](docs/DECISIONS.md) |
| [design](design/) | [Screen gallery](design/index.html) and [design tokens](design/tokens.css) |

## Toolchains

Install the tools for the projects you want to run. Start each command block at the repository root.

| Project | Required tools |
| --- | --- |
| Backend | [.NET SDK](https://dotnet.microsoft.com/download/dotnet/10.0) 10.0.400 from [global.json](global.json), PostgreSQL 18 and Docker for Testcontainers or a local PostgreSQL test server |
| Web | Node.js 24.21.0 from [.nvmrc](.nvmrc) with npm 11.19.0. `npm ci` installs Angular 22.3.3 and CLI 22.3.1 locally. |
| Android | [Flutter](https://docs.flutter.dev/install/archive) 3.50.0 from [.flutter-version](.flutter-version) with Dart 3.14.0. For APKs, install JDK 17, [Android SDK](https://docs.flutter.dev/platform-integration/android/setup) platform 36, build tools, platform tools and command-line tools. |

If you use nvm, run `nvm install` and `nvm use` at the root. For Android, check `flutter --version` and `flutter doctor -v`. Review SDK licenses with `flutter doctor --android-licenses`. CI uses Temurin 17.0.21.1+2 and the Gradle wrapper pins Gradle 9.5.0.

## Install dependencies

```sh
(cd backend && dotnet restore --locked-mode && dotnet tool restore)
(cd web && npm ci)
(cd mobile && flutter pub get --enforce-lockfile)
```

## Set up the backend database

Use a local PostgreSQL 18 development database or a Neon development branch. When running the API directly, apply EF Core migrations before starting it. The Render Docker image applies pending migrations at container startup using `ConnectionStrings__OurMoney`. It starts the API only after the migrations succeed and uses Development to serve Swagger UI at `/swagger`.

The migrations install the PostgreSQL triggers and live-category constraint before EF runs the seeder.

- Set `updated_at` with `clock_timestamp()` before insert and update on users, wallets, categories and transactions.
- Reject updates and deletes of system categories and prevent ownership changes on custom categories.
- On transaction insert or a change to `category_id` or `owner_id`, require a shared category or one owned by the transaction owner. The wallet still uses a composite foreign key.
- Keep the category ID foreign key and add `fk_transactions_live_category` with its generated column and unique key. This prevents a live transaction from referencing a deleted category, even during concurrent writes. Resolve any existing violations before adding the constraint.

EF seeds the eight shared categories during database initialization or `dotnet ef database update`. It inserts missing keys and preserves existing IDs. When upgrading a database with per-account system categories, consolidate each key into one ownerless row and repoint existing transaction references before enforcing global uniqueness.

The default launch profile runs the API in Development on port 5080. [appsettings.Development.json](backend/src/OurMoney.Api/appsettings.Development.json) selects `our_money` on `localhost:5432`. [Npgsql uses the OS username by default](https://www.npgsql.org/doc/connection-string-parameters.html). To override the connection for the API or EF tools, set `ConnectionStrings__OurMoney` in your shell.

```sh
export ConnectionStrings__OurMoney="Host=localhost;Port=5432;Database=our_money;Username=$USER"
```

For Neon, set `ConnectionStrings__OurMoney` to the branch's Npgsql connection string in your environment.

Git ignores both `.env.example` and `.env`. To reuse local settings, create the template and copy it without replacing an existing configuration.

```sh
test -f .env.example || printf '%s\n' 'ASPNETCORE_ENVIRONMENT=Development' 'ConnectionStrings__OurMoney="Host=localhost;Port=5432;Database=our_money;Username=$USER"' > .env.example
cp -n .env.example .env
```

The host does not read dotenv files automatically. To load a trusted `.env`, run `set -a && . ./.env && set +a` before the migration or run commands. Keep credentials out of tracked files.

Apply the migrations from the repository root.

```sh
(cd backend && dotnet ef database update --project src/OurMoney.Api)
```

## Run locally

Run each project in its own terminal. Start the API and web app together for the M0 prototype.

| Project | Command from the root | Destination |
| --- | --- | --- |
| Backend | `dotnet run --project backend/src/OurMoney.Api` | [localhost:5080](http://localhost:5080) |
| Web | `npm --prefix web start` | [localhost:4200](http://localhost:4200) |
| Android | `cd mobile && flutter run` | A running emulator or connected Android device. Use `flutter devices` to list targets. |

### Try the web prototype

Angular proxies `/api` requests to port 5080. To use another local API, set `OUR_MONEY_API` before starting the web server. Run `npm --prefix web run generate:api` after changing the shared OpenAPI contract. The lint command checks the generated client for drift.

1. Open [Our Money](http://localhost:4200), select **Create account** and register with an email address and a password of at least 6 characters.
2. Create a VND wallet. Use **+** to add an income in Deposit and expenses in Other. Pick **Add category** to create a custom category inside the transaction form.
3. Tap a transaction to edit or delete it. Exclude an expense from reports and reload. It still reduces the wallet balance.
4. Scroll left to browse older months. Tap a tab to load it, or use the arrow keys and press Enter. **This month** includes transactions through today. **Future** starts tomorrow and includes all later dates. New entries in Future default to tomorrow.
5. Open **View report** to see the same period and switch between income and expense totals. The wallet list and regular tabs show balances through today. Future shows the projected balance including every future transaction.

The session survives reloads in the same tab until the 15-minute access token expires. Sign out under **Account**.

### Run the browser demo

The Playwright tests exercise the complete web flow with the local API and a disposable PostgreSQL database. They require the backend tool restore above, PostgreSQL on localhost port 5432, `createdb` and `dropdb` on your path, and a local role that can create databases. Keep ports 4201 and 5081 free.

With Google Chrome installed, run `OUR_MONEY_BROWSER=chrome npm --prefix web run test:e2e`. For Playwright's bundled Chromium, run `cd web`, `npx playwright install chromium` and `npm run test:e2e`. Screenshots are available in `web/test-results/` after the run.

### Foundation endpoints

In Development, open [Swagger UI](http://localhost:5080/swagger) to browse the shared OpenAPI contract and try API requests.

- `GET /health` checks the API process and returns `Healthy`. It works without a database.
- `POST /api/v1/auth/signup` creates an account. All accounts share the same eight read-only system categories. Send JSON with `email` and `password` fields. New passwords must contain 6 to 128 characters.
- `POST /api/v1/auth/login` accepts the same fields. Both auth endpoints return a user ID and a bearer access token valid for 15 minutes.

The controllers validate JSON request models automatically. Invalid requests return HTTP 400 with `application/problem+json` and an `errors` object keyed by field or JSON path. See the [OpenAPI contract](shared/openapi/our-money.yaml) for response formats and error statuses.

### Core API

Use the sign-up or login access token in Swagger UI's **Authorize** dialog or send the `Authorization: Bearer <accessToken>` header. The endpoints below use the `/api/v1` prefix.

| Path | Operations |
| --- | --- |
| `/wallets` | GET current and projected balances and transaction counts. POST a name and three-letter uppercase currency to create a Regular wallet. |
| `/categories` | GET system keys and custom categories. POST a name and type (`income` or `expense`) to create a custom category. |
| `/transactions` | GET with optional `from`, `to` and `walletId`. POST a transaction using the example below. |
| `/reports` | GET with the same date bounds and either `currency=VND` for all wallets or `walletId=<id>` for one wallet. |

Both queries use the recorded local date. Supply ISO 8601 timestamps at local midnight. The start is inclusive and the end is exclusive. Omit either bound to leave that side open, or omit both for all time. These examples assume December 21 in Vietnam. The URL encodes the plus sign in the offset as `%2B`.

```http
GET /api/v1/transactions?from=2026-12-01T00:00:00%2B07:00&to=2026-12-22T00:00:00%2B07:00
GET /api/v1/reports?from=2026-12-22T00:00:00%2B07:00&currency=VND
GET /api/v1/wallets?asOf=2026-12-21
```

Both wallet GET endpoints accept an inclusive `asOf` date. The web app supplies today's local date. Without it, the API uses the current UTC date. `balanceMinor` includes entries through that day. `projectedBalanceMinor` and `transactionCount` cover all live entries. Report exclusions still affect both balances.

Append `/{id}` to the first three paths for GET, PUT and DELETE. PUT renames wallets and custom categories or edits a transaction. DELETE soft-deletes the record. Deleting a wallet hides its transactions. A live transaction still blocks category deletion when its wallet is hidden.

Use IDs returned by the wallet and category endpoints in this example.

```json
{
  "walletId": "019aa400-0000-7000-8000-000000000001",
  "categoryId": "019aa400-0000-7000-8000-000000000002",
  "amountMinor": 80000,
  "occurredAt": "2026-11-30T18:00:00Z",
  "localDate": "2026-12-01",
  "note": "Lunch",
  "includeInReports": true
}
```

Enter a positive integer in the wallet currency's minor unit. The selected category determines the direction. The example belongs to December by local date. Excluding a transaction from reports still affects the wallet balance. All-wallet reports list other currencies in `omittedCurrencies` until exchange rates are available.

## Run the pull request checks

After installing dependencies, run the same checks as [CI](.github/workflows/ci.yml).

Unit tests run without PostgreSQL. Integration tests start PostgreSQL 18.6 with Testcontainers by default. To use a local server, set `export OUR_MONEY_TEST_POSTGRES="Host=localhost;Port=5432;Username=$USER"` with a role that can create databases. For a persistent local setting in the IDE and CLI, put the following in the git-ignored `backend/tests/OurMoney.Api.Tests/.env.runsettings`. The shell variable takes precedence.

```xml
<RunSettings>
  <RunConfiguration>
    <EnvironmentVariables>
      <OUR_MONEY_TEST_POSTGRES>Host=localhost;Port=5432</OUR_MONEY_TEST_POSTGRES>
    </EnvironmentVariables>
  </RunConfiguration>
</RunSettings>
```

The build copies `.env.runsettings` beside the test assembly. The fixture reads it directly so running an individual test in the IDE uses the same local server as `dotnet test`. Rebuild the test project after changing the file.

The fixture replaces any supplied database name with a unique `our_money_test_…` name on the local server, applies the migrations and drops that database after the run.

```sh
cd backend
dotnet format --verify-no-changes --no-restore
dotnet build --configuration Release --no-restore
dotnet test --configuration Release --no-build
```

```sh
cd web
npm run lint
npm run build
npm test
```

```sh
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
```

The APK is written to `mobile/build/app/outputs/flutter-apk/app-debug.apk`. Flutter analysis and widget tests also work without the Android SDK.

## Pull request review

GitHub Actions runs the backend, web and Android jobs independently on pull requests. New commits cancel superseded runs. The workflow builds a debug APK and performs no deployment.

The [CodeRabbit GitHub App](https://github.com/apps/coderabbitai) reads [.coderabbit.yaml](.coderabbit.yaml) for advisory reviews. To enable it, choose **Only select repositories** in the app's GitHub installation settings and select `our-money`. Review the requested permissions and [plan](https://www.coderabbit.ai/pricing) before authorizing. The app runs separately from CI and needs no GitHub Actions secret. Automatic approvals are disabled.
