# Our Money

The M0 scaffold contains an empty ASP.NET Core host, a standalone Angular app and an Android-only Flutter app. The host returns HTTP 404 for every path. Both clients intentionally open to a blank screen.

| Directory | Contents |
| --- | --- |
| [backend](backend/) | .NET solution, API host and startup test |
| [web](web/) | Angular app and component test |
| [mobile](mobile/) | Flutter app, Android project and widget test |
| [shared](shared/) | Reserved locations for the [OpenAPI contract](shared/openapi/) and [report fixtures](shared/fixtures/reports/) |
| [docs](docs/) | [Plan](docs/PLAN.md), [design guide](docs/DESIGN.md) and [decisions](docs/DECISIONS.md) |
| [design](design/) | [Screen gallery](design/index.html) and [design tokens](design/tokens.css) |

## Toolchains

Install the tools for the projects you want to run. Start each command block at the repository root.

| Project | Required tools |
| --- | --- |
| Backend | [.NET SDK](https://dotnet.microsoft.com/download/dotnet/10.0) 10.0.400 from [global.json](global.json) |
| Web | Node.js 24.21.0 from [.nvmrc](.nvmrc) with npm 11.19.0. `npm ci` installs Angular 22.3.3 and CLI 22.3.1 locally. |
| Android | [Flutter](https://docs.flutter.dev/install/archive) 3.50.0 from [.flutter-version](.flutter-version) with Dart 3.14.0. For APKs, install JDK 17, [Android SDK](https://docs.flutter.dev/platform-integration/android/setup) platform 36, build tools, platform tools and command-line tools. |

If you use nvm, run `nvm install` and `nvm use` at the root. For Android, check `flutter --version` and `flutter doctor -v`. Review SDK licenses with `flutter doctor --android-licenses`. CI uses Temurin 17.0.21.1+2 and the Gradle wrapper pins Gradle 9.5.0.

## Install dependencies

```sh
(cd backend && dotnet restore --locked-mode)
(cd web && npm ci)
(cd mobile && flutter pub get --enforce-lockfile)
```

## Run locally

Run each project in its own terminal. The clients run independently of the API.

| Project | Command from the root | Destination |
| --- | --- | --- |
| Backend | `dotnet run --project backend/src/OurMoney.Api -- --urls http://localhost:5080` | [localhost:5080](http://localhost:5080) |
| Web | `npm --prefix web start` | [localhost:4200](http://localhost:4200) |
| Android | `cd mobile && flutter run` | A running emulator or connected Android device. Use `flutter devices` to list targets. |

### Optional local environment

The scaffold requires no credentials, database or migrations. PostgreSQL 18 on Neon is planned for the database milestone.

Git ignores both `.env.example` and `.env`. On a fresh clone, recreate the optional local template and copy it without replacing an existing configuration.

```sh
test -f .env.example || printf '%s\n' 'ASPNETCORE_URLS=http://localhost:5080' > .env.example
cp -n .env.example .env
```

To use the port from your own trusted `.env`, export its values before starting the backend. The host does not automatically read dotenv files.

```sh
(set -a && . ./.env && dotnet run --project backend/src/OurMoney.Api)
```

## Run the pull request checks

After installing dependencies, run the same checks as [CI](.github/workflows/ci.yml).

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
