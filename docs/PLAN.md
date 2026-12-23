# Family Expense Manager — Implementation Plan

*Release plan: V1 personal features, V2 import and export, V3 family sharing · prepared 29 November 2026 from the product interview (assumption numbers such as A23 refer to that interview’s spec)*

## 1. Releases and milestones

V1 delivers every personal feature on Android (offline-first, with sync) and on the web. V2 adds import and export, and V3 adds family sharing. Inside V1, each milestone ends with something you can use, and offline sync, the riskiest piece, is built before the rest.

| Release | Milestone | Outcome |
| --- | --- | --- |
| V1 | M0 | Web prototype for one user |
| V1 | M1 | Complete personal domain on API + web |
| V1 | M2 | Android offline app + sync |
| V1 | M3 | Budgets, photos, exchange rates |
| V1 | M4 | Polish, Vietnamese, distribution, V1 release |
| V2 | M5 | Import and export |
| V3 | M6 | Family sharing |

A milestone is done when its exit criteria hold, not on a date. Not yet scheduled: the iOS app, Apple sign-in and push notifications, which I assume come after V3 unless you decide otherwise.

## 2. Ground rules from day one

These are baked in at M0 so later milestones extend the code instead of rewriting it.

- **Repository:** one GitHub monorepo with /backend (ASP.NET Core), /web (Angular), /mobile (Flutter), /shared (report test fixtures and the OpenAPI contract), /docs (short decision notes) and /design (screens and tokens).
- **Pinned versions:** .NET 10 LTS, Angular 22.x, PostgreSQL 18 on Neon (confirm it is selectable), Flutter 3.50 (fall back to 3.47 if key plugins lag). Pin exact versions in the repo and check each library’s current docs when first adopting it.
- **Contract first:** the API is described by an OpenAPI document, and typed clients for Angular and Dart are generated from it, so the three codebases cannot drift apart.
- **Database conventions.** Synced tables use a client-generated UUIDv7 primary key, `client_updated_at`, an indexed `updated_at` set by a trigger on insert and update (A1a), and a soft-delete marker that keeps all fields. Domain rows carry an owner ID. Transactions also record who created and last edited them. An Identity account uses its own primary key and has no owner column.
- **Money and time:** amounts are integers in each currency’s minor unit, with no floats. A transaction stores the UTC instant plus the local date it was entered under.
- **One write path:** every mutation goes through application services, never ad-hoc SQL, so the rules (delete protection, transfer pairing, report-flag defaults) live in one place.
- **One access filter for domain data.** Until V3, signed-in users can read their own rows and shared system categories. V3 extends this filter to groups and adds tables for memberships and share links. Identity can look up live accounts before sign-in. Profile queries must explicitly select the authenticated user's ID.
- **Translations from the start:** no hard-coded UI strings. System categories are stored as keys and translated on the client.
- **Proposed libraries (my defaults, to confirm against current docs when adopted):** server with EF Core, Npgsql, FluentValidation, Serilog and Testcontainers; Flutter with Riverpod, Drift on SQLite and dio; Angular with standalone components and signals. Choose the web UI kit (Angular Material or light custom styling) at the start of M1 to fit the minimal design language.

## 3. Design: style, UX, foundations, themes and effects

The design language below comes from your brief and the interview. Screens are designed first, one milestone at a time with Claude Design (3.7), and then built in Angular and Flutter from the same foundations.

**3.1 Design language (your notes).**

- Mobile-first and responsive. The Android app works offline-first. The web app works online-first and is designed for a portrait mobile display.
- Modern, minimal and functional: every element earns its place.
- Simple and intuitive navigation.
- Smooth and meaningful interactions: motion explains what changed and never just decorates.
- Subtle separation: spacing, tone shifts and hairline dividers instead of heavy borders or shadows.
- Strong typography hierarchy: the amount and the key label read first, and secondary detail recedes.
- Restrained accent colors: one accent plus clear income and expense colors, with everything else neutral.
- Icons (avatars) for wallets, categories and events, chosen by the user.

**3.2 Design foundations.** Defined once as a style sheet before any screen, then shared by web and Android.

- **Color roles:** background, surface, text, muted text, accent, income, expense, warning and divider. Each role has a light value, a dark value and a custom-background variant. The first designs use a green accent, blue for inflow and red for outflow.
- **Type scale:** a small set of sizes and weights. Large amounts use tabular figures so columns line up, and Vietnamese diacritics and longer Vietnamese strings must fit.
- **Spacing, radius and separation:** one spacing scale, one radius set and minimal elevation.
- **Motion:** a few durations and easings, all switched off or reduced when the system asks for reduced motion.
- **Icons and avatars:** one consistent icon set plus a picker for wallets, categories and events.
- **Accessibility:** WCAG AA contrast in every theme, text scaling, screen-reader labels and touch targets large enough for one-handed use.
- **Single source:** the foundations are written once as tokens and exported as CSS variables for Angular and as a theme for Flutter, so both apps match.

**3.3 Themes.** The user chooses one of three. I assume the choice, the image and the blur level sync with the account, so the web app matches the phone.

- **Light** and **Dark.**
- **Custom background:** the user picks an image from the device and sets the blur. Content sits on a translucent surface with an automatic scrim so text stays readable on any image. The image is uploaded (resized and compressed first, one per user) so the web app and other devices can use it. I propose blurring it once on each device and caching the result, instead of blurring live, to save battery. The theme screen previews the choice on a miniature portrait transactions screen.
- Every screen is checked in all three themes, and contrast is verified on the custom-background examples. The first dark and image versions are drawn on the Transactions month screen. Dark uses darker surfaces with lighter accent, inflow and outflow colors. The image theme lets the blurred image fill the screen under a soft dark scrim, with white text and only faint glass panels for the lists, so the image stays visible while text keeps its contrast. The scrim gets stronger on brighter images.

**3.4 Effects.** **The app switches on one decorative effect at a time for a season or an anniversary. The user has a single Effects switch in Settings, off by default, that turns that effect on; outside a season the switch is disabled**.

- Snow falling.
- Coins falling.
- Tet blossom falling, as apricot or cherry blossom.
- Rules: effects never block taps, pause when the app is in the background, stay off when the system asks for reduced motion, and cap particle count and frame rate to save battery.

**3.5 UX principles and patterns.**

- **Fast entry:** adding a transaction takes few taps. The type is Expense, Income or Debt (transfers start from the wallet menu), and the screen has wallet, amount, category, note, date with previous-day and next-day buttons, participant (choose an existing one, type a new name to add it, or pick from the contacts list, which creates a participant from the contact’s display name; until the user grants contacts access, the picker shows a button to allow it instead of the contacts; the picker lists existing participants newest first, then contact names that are not already participants, and filters both as the user types), event, photos and an exclude-from-reports checkbox. Defaults are the last-used wallet, today’s date and recent categories.
- **Navigation:** a bottom bar with four tabs, Transactions, Budget, Debt and Account, and a large add button in the middle. I propose that wallets, categories, events, participants and settings live under Account. Reports have no tab: they open from the summary on the transactions screen.
- **Transactions by period:** the screen shows one period at a time: day, week, month, quarter, year, date range or all time. The user swipes left or right to the previous or next period, and the strip at the top shows the previous, current and next period. The current period reads “This month” (or this week, quarter or year), the previous one reads “Last month”, earlier ones show their date such as 09/2026, and the single tab on the right reads “Future”. Tapping the current period, or choosing Select period in the three-dot menu, opens the period picker: a minimal list of labels anchored where the menu opens. When the shown period is far from the current one, a floating icon-only button jumps back to the current period. Tapping the inflow, outflow and net summary, with a “View report” link next to the net value, opens the report. The report shows the same period strip, the totals in the base currency with the rate date, an expense or income breakdown by category with a donut chart, and a Debt row for balances, which are kept out of the totals.
- **Three-dot menu:** next to search, with three plain options and no descriptions: select period, edit balance (for the selected wallet) and transfer money (from that wallet to another). Transfer money uses the same form as add transaction, with an optional transfer fee. Edit balance asks for the new balance and records the difference as an income or expense in Other. With All wallets selected, I assume the two wallet actions ask the user to pick a wallet first.
- **Offline-first feedback:** no sync button. Pulling down on the transactions screen syncs, and the web app also refreshes on navigation. Photos show an uploading state, and a clear notice appears when the server rejects a change, showing amount, date, wallet and reason. Full resync and sync details live under Account.
- **Careful destructive actions:** confirmations that show counts and affected wallets when deleting a wallet, deleting or merging a category, and applying an edit to a transfer’s paired transaction. A category with transactions can’t be deleted, so the screen offers merge. The account-deletion screen says export arrives in V2.
- **Money display:** negative balances are allowed with no warning, credit wallets show the amount owed and the available credit, report totals show the base currency with the rate date and a note for missing rates, and debt without a person shows as “Someone”.
- **Report flag:** a transaction clearly shows whether it counts in reports, and archived wallets disappear from pickers.
- **Budgets:** the Budget tab has the tabs Finished (past budgets, to the left of This month), This month, This week, This year and custom ranges. A gauge shows the amount you can spend with total budgets, total spent and the end of the period, followed by a Create budget button. Each budget row shows its amount, what is left and a progress bar with a Today marker, with distinct states at 80% and 100%. A budget can cover several categories, and the budget detail repeats the gauge and breaks spending down by category.
- **States:** every screen has empty, loading, error, slow-network and offline states.
- **Languages:** English and Vietnamese, with all strings externalized.
- **V3 later:** “Private category” placeholders, created-by display and “Former member” labels are designed when sharing starts.

**3.6 Screens to design, by milestone.**

| Milestone | Screens and states to design first |
| --- | --- |
| M0 | Sign up and login, transactions by period (period strip, period picker, jump to the current period, three-dot menu), add and edit transaction (Expense, Income, Debt), wallet list with balances, report for the period |
| M1 | Category tree (applies to wallets, merge), wallet create and edit (Regular or Credit, icon), transfer money and edit balance (from the wallet menu), the Debt tab with per-person balances, events and participants, the report screen (period strip, category breakdown, debt row), settings (base currency, week start, language), email verification, password reset |
| M2 | Android shell with the four tabs, pull-to-refresh sync, rejected-change notice, contacts permission and list, Full resync, offline sign-in prompt, logout warning |
| M3 | Budget tabs (Finished, This month, This week, This year), add budget with several categories, budget detail by category, photo capture, attach and preview, exchange-rate states on transfers and reports |
| M4 | Theme chooser and custom-background setup, effects settings, account deletion, update prompt and forced update, APK download page |
| V2 | Import (column mapping, preview, errors) and export |
| V3 | Groups, invites, sharing controls and the placeholders above |

**3.7 How we design it.** With Claude Design, one milestone at a time:

1. Write the style sheet first (3.2) and approve it.
2. Prompt each screen with goal, layout, content and audience, and say portrait mobile first.
3. Ask for two or three variations of key screens such as add transaction.
4. Refine with chat for broad changes, inline comments for single elements and canvas edits for quick tweaks.
5. Check the states in 3.5 and every theme.
6. Export or hand off to Claude Code, save the version before trying a new direction, and implement from the approved tokens and screens.

**3.8 Design is done when,** for each milestone, every listed screen exists in light, dark and a custom-background example, with empty, loading, error and offline states, English plus a Vietnamese long-string check, contrast verified, and your approval before building starts.

**3.9 Open design decisions (my proposals, to confirm in the first designs).** Default theme (follow the system light or dark setting until you choose), where wallets, categories and settings live (proposed: under Account), accent color and typeface, icon style (outline icons), and whether an avatar may be a photo or only an icon and color. The calendar of seasonal effects is also open: which dates trigger snow, coins and blossom, and whether the server provides it so it can change without a new APK.

## 4. M0 — Web prototype

**Goal:** one user can sign up, record income and expense, and see a monthly report on the web, built on the conventions above so none of it is throwaway.

**Before starting:** create the Neon project and a dev branch; install the .NET 10 SDK, Node and the Angular CLI; create the GitHub repo. M0 runs locally, and hosting is decided later. The core screens are designed first (section 3).

**Steps:**

- **Step 1 — Foundation.** Repo structure and pinned versions. Migrations for users, wallets, categories and transactions with the conventions and the updated\_at trigger. Seed system categories as keys. API skeleton with a health check. Email + password sign-up and login with short-lived tokens.
- **Step 2 — Core API.** Wallets (Regular only, with a currency), custom flat categories, transactions (income or expense, amount, note, date, required category), soft delete, wallet balance and a monthly report by category. A few integration tests against real PostgreSQL.
- **Step 3 — Web UI.** Portrait-first Angular screens: login, the transactions screen by period, add and edit transaction, wallet list with balances and the report for the period. Light theme only. Finish with a demo run-through.

**Done when:** you can sign up, create a wallet, add at least five transactions across categories, and see correct balance and monthly totals after a page reload.

**Deliberately not in M0:** Google sign-in, email verification and reset, credit wallets, transfers, debt, parent categories, events, participants, photos, budgets, other report periods, dark theme, Vietnamese, offline, sync and family.

**If the prototype needs to shrink:** reduce the report to one total per category. Keep correctness over screens.

## 5. M1 — Personal domain on API and web

Completes the single-user product, online-first. Each package lists what “done” means.

- **1.1 Authentication.** Email verification and password reset, Google sign-in (verify the ID token, basic scopes only), auto-link by verified email, stateless ES256 access tokens (configurable, default 30 minutes), rotating refresh tokens (30 days sliding), Monday 02:00 UTC cleanup after seven days of expiry or revocation, a registration on/off switch and rate limits. Needs the email provider and domain decided first. *Done when:* every sign-in path works and an unverified email never links to a Google account.
- **1.2 Data model completion.** Remaining core tables and indexes, and system categories including debt directions. *Done when:* migrations apply to a fresh database and seeding can run twice safely.
- **1.3 Wallets.** Regular and Credit, credit limit, icon, archive. Opening balance is an ordinary transaction in the system Other category with an “Opening balance” note and the report flag set to exclude. Negative balances are allowed.
- **1.4 Categories.** Two-level tree with children only under expense and income, applies to chosen wallets or all, delete blocked while live transactions exist, children promoted when a parent is deleted, and merge within the same type (the source stays, A45).
- **1.5 Transactions.** Debt categories with fixed direction and an optional participant (empty shows as “Someone”), report-flag defaults that re-apply on category change (A8), the adjust-balance action, and transfers (two paired transactions, both amounts typed, stored rate, confirm-for-the-pair on edit, delete and flag change), with an optional transfer fee that adds a separate expense in Other on the sending wallet, with a note naming both wallets. Each side of a transfer gets a default note, for example “Transfer to Bank” on the sending transaction and “Transfer from Cash” on the paired one. Confirmation payloads include counts and affected wallets.
- **1.6 Events and participants.** Events have full CRUD. Participants are created from the participant picker in add transaction (typed name, existing, or from contacts) and can be renamed or deleted from the Participants list.
- **1.7 Reports API.** Daily, weekly, monthly, quarterly, yearly, custom ranges and all time, totals by category, the separate debt section, per-person debt balances, the include flag, and the week-start setting. Until exchange rates arrive in M3, totals count wallets in the base currency and show a note for the others.
- **1.8 Web app.** All screens for the packages above, navigation, empty and error states, light and dark themes, English strings externalized.
- **1.9 Tests and CI.** GitHub Actions on every pull request, unit tests for the rules, and the first shared report fixtures in /shared.

**Milestone done when:** every in-scope single-user flow works on the web with correct balances and CI is green.

## 6. M2 — Android offline app and sync

The riskiest milestone. The server side of sync comes first, so the app is built against a working contract.

- **2.1 Sync API.** One push request carries everything. The server orders parents before children, commits in small chunks (which keeps the 5-second pull window safe) and returns an accept or reject result per record. Last-write-wins uses a clamped client\_updated\_at, and a rejected parent rejects its children. Pull returns rows with updated\_at at or after the cursor minus the configurable window, across all entity types, gzip-compressed and unpaginated. Requests carry an app-version header and the server enforces a minimum version.
- **2.2 Flutter foundation.** Project and CI build, navigation, light and dark themes, translations, Riverpod, a Drift schema that mirrors the server, and the generated API client.
- **2.3 Sync engine.** Push first, then pull. A per-device cursor is the maximum updated\_at returned, and stays unchanged when nothing comes back. Local rows are overwritten except those with unsynced local changes (A56). Rejected changes are reported to the user with amount, date, wallet and reason, with no retry list. A Full resync button in Settings. Sync runs on open, on pull-to-refresh and after edits.
- **2.4 Core screens.** Wallets, categories, transactions including transfers and debt, events, participants chosen from the contacts list once the user grants read permission, and local reports from SQLite using the shared fixtures.
- **2.5 Account and session.** Google sign-in on Android, tokens in the Android Keystore, offline behavior after the token expires, a logout wipe with a warning, and cloud auto-backup disabled.
- **2.6 Sync test harness.** Automated scenarios for offline edits, conflicting edits from two devices, tombstones, clock skew, an interrupted push and a full resync.

**Milestone done when:** you can use the Android app on your own money for a week, including in airplane mode, two devices on one account converge, and all shared report fixtures pass on server, web and mobile. This is the first point where you should start using it yourself.

## 7. M3 — Budgets, photos, exchange rates

- **3.1 Budgets.** One or more categories (each including its children) or all expense categories, one wallet or all, weekly, monthly, yearly or custom range, repeatable for the first three, only transactions flagged for reports, 80% and 100% warning states, computed locally on mobile and through the API on web.
- **3.2 Photos.** Client resize and compress, up to 5 per transaction, a separate upload queue after sync, server re-encode with EXIF and GPS stripped plus a thumbnail (check the image library’s licence), a private bucket with permission-checked access, lazy download with a capped cache, and the 30-day purge job that also covers deleted wallets. Start with the presigned-URL spike (section 12).
- **3.3 Exchange rates.** Daily fetch job, latest rate per pair synced to the apps, editable prefill of the received amount on transfers, base-currency totals in reports and budgets labeled with the rate date, and a note when a rate is missing. Needs the provider chosen.
- **3.4 Hardening and tests.**

**Milestone done when:** a photo taken offline reaches your other devices and the web app after reconnect, and reports show one correct total across currencies.

## 8. M4 — Polish, distribution, V1 release

- **4.1 Themes and effects.** Light, dark and a custom blurred background whose image is uploaded so the web app can use it, and one Effects switch that turns on the seasonal effect the app picks, off by default and respecting reduced motion.
- **4.2 Vietnamese.** Translations and a review of date, number and currency formatting.
- **4.3 Account deletion.** 14-day grace period, then a purge of the user’s data and stored files. The confirmation screen says that export arrives only in V2.
- **4.4 APK pipeline and download page.** Signed release built by GitHub Actions on a tag, keystore backed up before the first release, a download page with an install guide, and in-app update prompts with a forced update below the minimum version.
- **4.5 Monitoring.** One crash and error tool across the three apps with scrubbing of amounts, notes and names, and email alerts for repeated errors or downtime.
- **4.6 Hardening.** Rate limits, a tested backup and restore plan, privacy text that states the retention facts, a performance check at 50,000 transactions, and an accessibility pass.
- **4.7 Release checklist.** Test on two real devices, run the done-criteria and release to family.

**Milestone done when:** the v1 definition of done holds. Every in-scope flow works offline on Android, two devices on one account pass the sync and conflict tests, accounts can be deleted, and there are no known data-loss bugs.

## 9. V2 — Import and export

V2 is milestone M5. The interview did not define its scope, so the items below are my proposed defaults, to confirm before V2 starts.

- **5.1 Export.** Download your own data from the web and from Android: a CSV of transactions (wallet, category, amount, currency, date, note, event, participant) and a full JSON backup of wallets, categories, events, participants and budgets.
- **5.2 Import.** CSV import with column mapping, a preview that lists validation errors and likely duplicates, and the ability to remove everything one import created. A JSON import restores a full backup.
- **5.3 Rules.** Imported records follow every normal rule: required category, wallet currency, report-flag defaults and soft delete, and they sync like any other record.
- **5.4 Open questions.** Which file formats you need (bank CSV layouts, Excel), whether photos belong in a backup, and whether export must work offline on Android.

**Milestone done when:** a user can export everything, import it into a fresh account, and get identical balances and reports.

## 10. V3 — Family sharing

V3 is milestone M6. It applies everything agreed in the interview about sharing, and the V1 groundwork (owner column, one access filter, versioned API) keeps it additive.

- **6.1 Groups and roles.** Single Owner, Member and Read-only. Leave, remove, transfer ownership and delete a group. Read-only is enforced on the server (A4).
- **6.2 Invites.** Emailed single-use link valid for 7 days with the inviter’s chosen role, revoke and resend, and invites that wait for people who have no account yet (A24).
- **6.3 Sharing rules.** Share links per object and group for wallets, categories, events, participants and budgets, multi-group sharing, the rule that an item must be shared with every group the wallet is in (A15), un-share behavior (a “Private category” placeholder, and null for events and participants), highest role wins, owner-only edits of the objects themselves, and any Owner or Member can edit any transaction in a shared wallet (A23).
- **6.4 Sync extensions.** Memberships and share links become synced entities. A pull returns everything visible through a new link, clients purge what they can no longer access, and pushes from revoked users are rejected with a notice.
- **6.5 Account deletion with groups.** A banner for the group during the grace period, others’ transactions kept as “Former member”, and owners transfer or delete their groups first (A19, A31, A35, A43).
- **6.6 Apps and tests.** Group screens, invite acceptance, sharing controls and created-by display on web and Android. Tests cover the permission matrix, removal and revocation while offline, multi-group visibility and two-user conflicts.

**Milestone done when:** two real users in one family share a wallet, work offline, reconnect and converge, and removing one of them cuts access on their device at the next sync.

## 11. Quality, CI/CD and environments

- **Pull requests:** server build, unit and integration tests on real PostgreSQL (Testcontainers), web lint and tests, Flutter analyze and tests.
- **Release tag:** signed APK attached to a GitHub release (M4). API and web deploy once hosting is chosen.
- **Environments:** local, staging and production, each on its own Neon branch. Secrets live in GitHub and the host, never in the repo or the APK. Google client IDs are not secrets.
- **Bug rule:** any bug in balances, sync or permissions gets a regression test before the fix.
- **Decision notes:** record each architecture choice in /docs in a few lines, so a future you (or a second developer) can see why.

## 12. Decisions and spikes

| Item | Needed by | Why |
| --- | --- | --- |
| Hosting for API and web | Before M1 ends, or earlier if others should try the prototype | You deferred it. A host in Singapore keeps latency low. |
| Domain and email provider | Start of M1 (package 1.1) | Verification and password-reset emails. |
| Spike: Flutter 3.50 plugin compatibility | Before M2 | Fall back to 3.47 if key plugins lag. |
| Spike: Google sign-in on a sideloaded APK | Start of M2 | Needs package name and signing fingerprint. Create the release keystore now and back it up. |
| Crash tool | Install during M2, finish in M4 | There is no Play Console to catch crashes. |
| Spike: Neon presigned URLs with the .NET S3 client | Before M3 | Fallback is the API streaming images after a permission check. |
| Exchange-rate provider (VND coverage, limits, price) | Before package 3.3 | Daily fetch of the latest rates. |
| Neon backup and restore options | M4 | Verify current options and test a restore. |
| Import and export formats | Start of M5 | Not discussed yet: bank CSV layouts, Excel, photos in backups. |

## 13. If scope must shrink: cut order

Cut in this order and release without them: falling effects; custom blurred background; contacts picker (typed names only); transfer prefill (user types the received amount); repeatable budgets; Vietnamese strings (English first). **Never cut:** sync and balance tests, delete protection, account deletion and the keystore backup.

## 14. Top risks and first actions

- **Sync correctness.** Mitigated by chunked commits, the sync test harness and the Full resync button.
- **Three implementations of the rules.** Mitigated by shared report fixtures and generated API clients.
- **Neon storage is in beta.** Mitigated by the presigned-URL spike and a thin storage interface.
- **Solo with no reviewer.** Mitigated by CI, small commits and decision notes.
- **Lost signing key.** It would force every user to reinstall. Back up the keystore before the first release.
- **Sharing added after launch.** V3 changes visibility rules on live data and old app versions. Mitigated by the owner column and single access filter from the start, additive tables, and the versioned API with a minimum app version.
- **No data export until V2.** V1 users cannot take their data out before deleting an account, and the deletion screen says so.

**First actions (before starting):**

1. Create the Neon project with a dev branch and note the PostgreSQL version available.
2. Create the GitHub repo with the folder layout from section 2.
3. Install the .NET 10 SDK, Node and the Angular CLI, and pin the versions.
4. Scaffold the API with a health check and the first migration (step 1 of M0).
