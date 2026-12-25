# Our Money

Our Money pairs an Angular web app with an ASP.NET Core API and PostgreSQL. Sign up, create Regular and Credit wallets, record income and expenses, and review monthly totals by category. The Android foundation includes navigation, appearance and language settings, a local ledger schema, and a typed API client.

| Directory | Contents |
| --- | --- |
| [backend](backend/) | .NET solution, API controllers, EF Core model and tests |
| [web](web/) | Angular app, generated API client, unit and browser tests |
| [mobile](mobile/) | Flutter Android app, Drift schema, generated API client and tests |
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

- Set `updated_at` with `clock_timestamp()` before insert and update on users, wallets, categories, category assignments, events, participants and transactions.
- Reject updates and deletes of system categories and prevent ownership changes on custom categories.
- On transaction insert or a change to `category_id` or `owner_id`, require a shared category or one owned by the transaction owner. The wallet still uses a composite foreign key.
- Keep the category ID foreign key and add `fk_transactions_live_category` with its generated column and unique key. This prevents a live transaction from referencing a deleted category, even during concurrent writes. Resolve any existing violations before adding the constraint.

EF seeds 82 locked shared categories when the database reaches the latest migration. Running `dotnet ef database update` again inserts missing keys and preserves existing IDs. The default category list exposes 78 income and expense categories. Category management uses `includeDebt=true` for all 82. Each user can choose wallets and hide categories from transaction creation without changing the shared definitions. Debt transactions are reserved for package 1.5. When upgrading a database with per-account system categories, consolidate each key into one ownerless row and repoint existing transaction references before enforcing global uniqueness.

The default launch profile runs the API in Development on port 5080. [appsettings.Development.json](backend/src/OurMoney.Api/appsettings.Development.json) selects `our_money` on `localhost:5432`. [Npgsql uses the OS username by default](https://www.npgsql.org/doc/connection-string-parameters.html). To override the connection for the API or EF tools, set `ConnectionStrings__OurMoney` in your shell.

```sh
export ConnectionStrings__OurMoney="Host=localhost;Port=5432;Database=our_money;Username=$USER"
```

For Neon, set `ConnectionStrings__OurMoney` to the branch's Npgsql connection string in your environment.

Git ignores both `.env.example` and `.env`. To reuse local settings, create the template and copy it without replacing an existing configuration.

```sh
test -f .env.example || cat > .env.example <<'EOF'
ASPNETCORE_ENVIRONMENT=Development
ASPNETCORE_URLS=http://localhost:5080
ConnectionStrings__OurMoney="Host=localhost;Port=5432;Database=our_money"
Auth__WebUrl=http://localhost:4200
Auth__CaptureDirectory=../../artifacts/mail
Auth__RegistrationEnabled=true
Auth__AccessTokenMinutes=30
Auth__From=noreply@om.ap.vn
Auth__EmailTransport=Resend
EOF
cp -n .env.example .env
chmod 600 .env
if ! grep -Eq '^(export )?Auth__JwtPrivateKey=' .env; then
  key=$(openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 |
    openssl pkcs8 -topk8 -nocrypt -outform DER | openssl base64 -A)
  test -n "$key" && printf '\nAuth__JwtPrivateKey=%s\n' "$key" >> .env
  unset key
fi
```

The .NET host does not read dotenv files automatically. In the API terminal, run `set -a && . ./.env && set +a` from the repository root before migrating or starting the API. Load only trusted files. Keep credentials out of tracked files and the web terminal.

Apply the migrations from the repository root.

```sh
(cd backend && dotnet ef database update --project src/OurMoney.Api)
```

## Configure authentication

For local signup and password reset, the template above captures email in `backend/artifacts/mail/`. The relative path starts at the API working directory, `backend/src/OurMoney.Api`. Open the private `link` from the latest JSON file in the browser. Capture takes precedence over live delivery in Development and Testing, so no email key is needed. For local Google sign-in, authorize `http://localhost:4200` as a JavaScript origin on your web client and set `Auth__GoogleClientId` in `.env`.

To send real messages from the local API, set `Auth__CaptureDirectory=` (empty) in the ignored `.env`, keep `Auth__EmailTransport=Resend` and set `Auth__ResendApiKey` to a sending key for the verified domain. Reload the file in the API terminal and restart the API. Open the emailed link on the computer running the web app at `http://localhost:4200`. Restore `Auth__CaptureDirectory=../../artifacts/mail` to return to local capture.

The API requires an ES256 signing key at startup. The setup above generates a local key with OpenSSL. For deployment, generate a separate P-256 key, store it as `Auth__JwtPrivateKey` in the deployment secret manager and share it across API instances. Keep it out of the web build. To rotate keys, set `Auth__JwtPreviousPublicKey` to the old public key when switching to a new private key. Remove the old public key once the last JWT it signed has expired, allowing for 30 seconds of clock skew.

For deployment, leave `Auth__CaptureDirectory` unset. Serve the web app and the proxied `/api` routes on the same HTTPS origin. Persist the ASP.NET Core Data Protection key ring securely across restarts and instances so unexpired email links remain valid.

| API environment variable | Purpose |
| --- | --- |
| `Auth__AccessTokenMinutes` | Positive whole minutes, default `30`. Reload the environment and restart the API to change the lifetime for new JWTs. |
| `Auth__JwtPrivateKey` | Required base64-encoded PKCS#8 DER P-256 private key. |
| `Auth__JwtPreviousPublicKey` | Optional base64-encoded SubjectPublicKeyInfo DER P-256 public key during rotation. |
| `Auth__WebUrl` | Public HTTPS origin for email links. Development and local test capture also accept HTTP on loopback. |
| `Auth__From` | Sender address authorized by the provider, e.g. `noreply@om.ap.vn`. |
| `Auth__EmailTransport` | `Resend` (default, HTTPS) or `Smtp`. Use one transport per deployment. |
| `Auth__ResendApiKey` | Server secret for the Resend API or Resend SMTP. |
| `Auth__SmtpHost` | SMTP server. Defaults to `smtp.resend.com`. |
| `Auth__SmtpPort` | Defaults to 2587 for Resend and 587 for other hosts. Ports 465 and 2465 use implicit TLS. All other ports require STARTTLS. |
| `Auth__SmtpUsername` | Defaults to `resend` for Resend and to the sender address for other hosts. |
| `Auth__SmtpPassword` | Server secret required for any SMTP host other than `smtp.resend.com`. |
| `Auth__GoogleClientId` | Google web client ID. Register the exact web origin in Google Cloud. Leaving it unset hides the Google button. |
| `Auth__RegistrationEnabled` | Defaults to `true`. Set to `false` to stop new password and Google registrations. |
| `Auth__RequestsPerMinute` | Defaults to 10 per authentication POST per remote IP on one instance. A reverse proxy can make clients share an IP. Configure trusted forwarding or enforce client limits at the edge when deploying behind a proxy. |

### Session lifecycle

The API validates the ES256 signature, issuer, audience, lifetime and account ID without a session query. After logout, password reset or account deletion, previously issued JWTs remain usable until expiry plus up to 30 seconds. Logout revokes the current refresh cookie, password reset revokes all refresh sessions for that user, and deleted accounts cannot refresh.

On upgrade, existing opaque access tokens receive a 401. The web client exchanges a valid refresh cookie for a JWT. The migration caps existing refresh sessions at 30 days from upgrade and preserves earlier expiry dates. Every successful refresh rotates the cookie and resets its lifetime to 30 days.

Every Monday at 02:00 UTC, the API permanently deletes refresh sessions expired or revoked for at least seven days, in batches of 1,000. A sleeping host catches up on startup using the latest scheduled Monday cutoff. Failed runs retry after one hour. Logs include the number of rows removed and the duration.

### Set up delivery for om.ap.vn

1. Add `om.ap.vn` in [Resend Domains](https://resend.com/domains). Copy the exact sending DNS records shown there to your DNS provider, including DKIM and SPF. Leave existing inbound mail records in place. Wait for [domain verification](https://resend.com/docs/dashboard/domains/introduction) and keep click tracking off for authentication links.
2. Create a [sending-only API key](https://resend.com/changelog/new-api-key-permissions) restricted to `om.ap.vn`. Save it as `Auth__ResendApiKey` in the backend service's environment. Keep keys and SMTP passwords out of the web build, repository and logs.
3. Set `Auth__From=noreply@om.ap.vn` and `Auth__WebUrl=https://our-money-rosy.vercel.app` on the API. Set `Auth__EmailTransport=Resend` for HTTPS. For [Resend SMTP](https://resend.com/docs/send-with-smtp), set `Auth__EmailTransport=Smtp` with the default SMTP settings. Both use the same key. [Render Free](https://render.com/docs/free) blocks outbound ports 25, 465 and 587.
4. To enable Google sign-in, set `Auth__GoogleClientId` to the web client ID from project `our-money-668`. Its authorized JavaScript origins must include the public web origin. Google sign-in needs no mailbox access.
5. Apply the authentication migration and deploy the matching API and web app. Try signup with a mailbox you control, complete it, sign out and test **Forgot password?**. Check the sender and link origin in both messages.

Existing M0 users must sign in again. If their email is unverified, entering the correct password offers **Resend verification email**. Google accounts using third-party email may also receive a confirmation link. Open it and choose the same Google account.

## Run locally

Run each project in its own terminal. Start the API and web app together.

| Project | Command from the root | Destination |
| --- | --- | --- |
| Backend | `dotnet run --project backend/src/OurMoney.Api` | [localhost:5080](http://localhost:5080) |
| Web | `npm --prefix web start` | [localhost:4200](http://localhost:4200) |
| Android | `cd mobile && flutter run` | A running emulator or connected Android device. Use `flutter devices` to list targets. |

### Try the web prototype

Angular proxies `/api` requests to port 5080. To use another local API, set `OUR_MONEY_API` before starting the web server. Run `npm --prefix web run generate:api` after changing the shared OpenAPI contract. The lint command checks the generated client for drift.

1. Open [Our Money](http://localhost:4200), select **Create account** and enter just your email. Select **Send verification link** and open the link within one hour. Check the address, choose a password of 6 to 128 characters and select **Finish signup** to create the account and sign in.
2. Your new account starts with **Leather Wallet**, a Regular wallet with a zero VND balance. Use **+** to add an income in Deposit and expenses in Other. Pick **Add category** to create a custom category inside the transaction form.
3. Tap a transaction to edit or delete it. Exclude an expense from reports and reload. It still reduces the wallet balance.
4. Scroll left to browse older months. Tap a tab to load it, or use the arrow keys and press Enter. **This month** includes transactions through today. **Future** starts tomorrow and includes all later dates. New entries in Future default to tomorrow.
5. Open **View report** to see the same period and switch between income and expense totals. The wallet list and regular tabs show balances through today. Future shows the projected balance including every future transaction.

The browser keeps the access JWT in memory and renews it on reload or an authenticated 401 using a rotating 30-day refresh cookie. Sign out under **Account**.

### Sign in on Android

The Android app uses `https://om.ap.vn` by default. For a test deployment with a trusted TLS certificate, pass `--dart-define=OUR_MONEY_API_URL=https://your-test-host` to `flutter run` or `flutter build apk`. Configure `Auth__GoogleClientId` on that API with the Google web OAuth client ID.

For a sideload test, run `./gradlew :app:signingReport` in `mobile/android/`. In the same Google Cloud project as the web client, create an **Android** OAuth client for the APK’s `applicationId` and signing certificate SHA-1. The current debug application ID is `com.example.our_money`. Use the fingerprint of the APK you actually install. Debug and release signing certificates require separate registrations. [Google Android client authentication](https://developers.google.com/android/guides/client-auth)

Install on a device or emulator with Google Play services. Sign in while online, let the first sync complete, and reopen the app in airplane mode. The ledger remains available locally and new changes queue for sync. If the server requires a fresh sign-in, use the same Google account from **Account**. A third-party email confirmation opens the web sign-in page. Finish it there and then try Android sign-in again. **Sign out** warns about unsynced changes and removes the local ledger and credentials, including while offline. [Google Sign-In for Flutter on Android](https://pub.dev/packages/google_sign_in_android)

### Run the browser tests

`npm --prefix web run test:e2e` runs Chromium against Angular on port 4202 with API responses mocked in Playwright. It covers form submissions, navigation, touch gestures, layout, error handling and the simulated Google widget.

`npm --prefix web run test:e2e:live` runs two journeys through the local API and a disposable PostgreSQL database. One verifies email sign-up, restoring a session after reload, sign-out and password reset. The other saves a transaction and verifies the persisted wallet balance and report after reload. Run the backend tool restore above, make sure `createdb` and `dropdb` are on your path and use a local PostgreSQL role that can create databases. PostgreSQL defaults to localhost port 5432. Set `PGPORT` for another local port. Keep ports 4201 and 5081 free.

Install Playwright's bundled Chromium with `npx playwright install chromium` from `web/`, or set `OUR_MONEY_BROWSER=chrome` to run either command with installed Google Chrome. Failures retain screenshots and traces under `web/test-results/`.

### Run the live sync tests

With the pinned Node, .NET, and Flutter SDKs, run `dotnet restore --locked-mode` and `dotnet tool restore` in `backend/`, then `flutter pub get --enforce-lockfile` in `mobile/`. Use PostgreSQL 18 on loopback with `createdb` and `dropdb` on your path and a role that can create databases. The runner accepts `PGHOST`, `PGPORT`, `PGUSER`, and `PGPASSWORD`.

```sh
cd mobile
node tool/test-sync-live.mjs
```

The runner starts the real API with a disposable database and email inbox. Two independent SQLite files represent Android devices on one account. The tests cover offline edits, conflicts, clock skew, tombstones, replay after a lost push response, and Full resync. The Android CI job runs this suite alongside the regular Flutter tests.

### Foundation endpoints

In Development, open [Swagger UI](http://localhost:5080/swagger) to browse the shared OpenAPI contract and try API requests.

- `GET /health` checks the API process and returns `Healthy`. It works without a database.
- `GET /api/v1/auth/options` returns the registration switch and public Google client ID.
- Under `/api/v1/auth/`, POST `signup` with only `email` to receive a verification link. Success returns 204 and leaves the account database unchanged.
- POST `verify-email/preview` with the fragment's `token` to display the email address. POST `verify-email` with `token` and `password` to create the verified account and receive a session. Once confirmed, every outstanding signup link for that address becomes invalid.
- POST `resend-verification` or `forgot-password` with `email`. POST `reset-password` with `userId`, `token` and the new `password`. Reset revokes all previous refresh sessions.
- POST `login` with email and password or `google` with a Google `idToken`. A 428 response requests additional mailbox verification. Repeat Google sign-in with the emailed `emailProof`. Successful login returns the user ID, email, bearer token and expiry, and sets the refresh cookie.
- POST `google/reauth` with a Google `idToken` and `expectedUserId` to renew the session for an existing Google link. A `409` response means the Google account does not match the specified Our Money account.
- POST `refresh` to rotate the cookie and receive another access token. POST `logout` to revoke the session and clear the cookie.

The controllers validate JSON request models automatically. Invalid requests return HTTP 400 with `application/problem+json` and an `errors` object keyed by field or JSON path. See the [OpenAPI contract](shared/openapi/our-money.yaml) for response formats and error statuses.

### Core API

Use the login access token in Swagger UI's **Authorize** dialog or send the `Authorization: Bearer <accessToken>` header. The endpoints below use the `/api/v1` prefix.

| Path | Operations |
| --- | --- |
| `/wallets` | GET active and archived wallets, balances, credit details and transaction counts. POST a name and currency, with optional `type` (`regular` or `credit`), `icon`, `creditLimitMinor`, `openingBalanceMinor` and `localDate`. A nonzero opening requires the local date. Use a negative opening for an amount owed. |
| `/categories` | GET system keys and custom categories. POST a name and type (`income` or `expense`) to create a custom category. |
| `/transactions` | GET with optional `from`, `to` and `walletId`. POST a transaction using the example below. |
| `/reports` | GET included income and expenses by category plus separate debt activity. Use `period=day`, `week`, `month`, `quarter`, `year`, `custom` or `all` and an optional `walletId`. Named periods use the account base currency. |
| `/reports/debts` | GET all-time debt balances by person, including settled balances and entries excluded from reports. |
| `/reports/settings` | GET or PUT the account’s `baseCurrency` and `weekStartsOn` (0 for Sunday through 6 for Saturday). PUT requires both fields. |

Transaction and report queries use the recorded local date. For calendar periods, send today's local date as `asOf` and optionally a date within the desired period as `anchor`. The current period includes entries through today. A custom report takes both `from` and `to` as ISO 8601 timestamps at local midnight. The start is inclusive and the end is exclusive.

Without `period`, reports accept the original optional date bounds with either `currency` for all wallets or `walletId` for a single wallet in its own currency. These examples assume December 21 in Vietnam. The URL encodes the plus sign in the offset as `%2B`.

```http
GET /api/v1/transactions?from=2026-12-01T00:00:00%2B07:00&to=2026-12-22T00:00:00%2B07:00
GET /api/v1/reports?period=week&anchor=2026-12-14&asOf=2026-12-21
GET /api/v1/reports?period=custom&from=2026-12-01T00:00:00%2B07:00&to=2026-12-22T00:00:00%2B07:00
GET /api/v1/reports?from=2026-12-22T00:00:00%2B07:00&currency=VND
GET /api/v1/wallets?asOf=2026-12-21
```

Both wallet GET endpoints accept an inclusive `asOf` date. The web app supplies today's local date. Without it, the API uses the current UTC date. `balanceMinor` includes entries through that day. `projectedBalanceMinor` and `transactionCount` cover all live entries. Report exclusions still affect both balances.

Append `/{id}` to the first three paths for GET, PUT and DELETE. Wallet PUT requires a name and accepts an icon key, credit limit and archive flag. Omitted fields retain their values. Use null to clear the limit or icon. Category PUT renames a custom category and transaction PUT edits a transaction. DELETE soft-deletes the record. Deleting a wallet hides its transactions. A live transaction still blocks category deletion when its wallet is hidden.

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

### Manage icon packs

The app bundles [the catalog](shared/icons/catalog.json) locally. `GET /api/v1/icon-packs` lists the signed-in account’s available packs. Every account has `basic`, `system`, `banks` and `ewallets` for free. Optional keys are `travel`, `celebrations`, `culture`, `lifestyle` and `finance`.

Run an operator command from `backend/` with `ConnectionStrings__OurMoney` set to the intended migrated database. Replace `USER_UUID` with the account’s `users.id` and choose one command.

```sh
dotnet run --no-launch-profile --project src/OurMoney.Api -- icon-pack grant USER_UUID travel
dotnet run --no-launch-profile --project src/OurMoney.Api -- icon-pack revoke USER_UUID travel
```

Reopen the icon picker to see changed access. Revoking access preserves existing selections. See [icon sources and rights](shared/icons/README.md) before distributing brand assets.

## Run the pull request checks

After installing dependencies, run the same checks as [CI](.github/workflows/ci.yml).

The [shared report fixtures](shared/fixtures/reports/) cover local calendar boundaries, wallet balances, category totals, debt and omitted currencies. The backend and web tests read the same JSON files. The live browser journey seeds the shared activity through the API, enters one transaction through the web form and checks the results after a reload.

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
npx playwright install chromium
npm run test:e2e
npm run test:e2e:live
```

The live suite needs the [local PostgreSQL and EF tools](#run-the-browser-tests). On Linux, use `npx playwright install --with-deps chromium` to install browser system dependencies too.

```sh
cd mobile
flutter gen-l10n
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --no-pub
flutter test --no-pub
flutter build apk --debug --no-pub
```

The APK is written to `mobile/build/app/outputs/flutter-apk/app-debug.apk`. Flutter analysis and widget tests also work without the Android SDK.

Regenerate the Android sources after changing the API contract, design tokens, shared currency precision, or Drift schema.

```sh
cd mobile
dart run tool/generate_api.dart
dart run tool/generate_tokens.dart
dart run tool/generate_currency_minor_units.dart
dart format lib/api/client.g.dart lib/app/design_tokens.g.dart lib/data/currency_minor_units.g.dart
dart run build_runner build
```

## Pull request review

GitHub Actions runs the backend, web and Android jobs independently on every pull request. New commits cancel superseded runs. The backend uses Testcontainers. The web job runs both Chromium suites and uses a disposable PostgreSQL 18.6 service for the two live journeys. The Android job builds a debug APK. The workflow performs no deployment.

The [CodeRabbit GitHub App](https://github.com/apps/coderabbitai) reads [.coderabbit.yaml](.coderabbit.yaml) for advisory reviews. To enable it, choose **Only select repositories** in the app's GitHub installation settings and select `our-money`. Review the requested permissions and [plan](https://www.coderabbit.ai/pricing) before authorizing. The app runs separately from CI and needs no GitHub Actions secret. Automatic approvals are disabled.
