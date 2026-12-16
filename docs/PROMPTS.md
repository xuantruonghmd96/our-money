# Starter prompts

Paste one at a time into Codex (CLI, IDE or the app). Review the plan it proposes before you let it write code.

## 0. Scaffold the repo
Read AGENTS.md and docs/PLAN.md section 2 (ground rules). Create the monorepo layout (/backend, /web, /mobile, /shared, /docs, /design) with pinned versions (global.json, .nvmrc, Flutter version file), a README with the run commands, a git-ignored .env.example, and GitHub Actions that build and test each project on pull requests. Do not write feature code yet. Propose the plan first, then wait for my approval.

## 1. M0 web prototype
Read AGENTS.md, docs/PLAN.md section 4 (M0) and docs/DESIGN.md. Use these screens as the visual spec: design/screens/Main.html (transactions by period, month only for now), AddTransaction.html, WalletsList.html, Report.html. Light theme only.
Build in this order, one step per commit, and stop for review after each:
1. Foundation: migrations for users, wallets, categories, transactions with the data conventions in AGENTS.md (UUIDv7, client_updated_at, trigger-set updated_at, soft delete, minor-unit amounts), seeded system categories as keys, API skeleton with a health check, email and password sign-up and login with short-lived tokens.
2. Core API: wallets (Regular only, with currency), custom flat categories, transactions (income or expense, required category), soft delete, wallet balance, monthly report by category. Integration tests on real PostgreSQL.
3. Web UI (Angular, portrait first): login, transactions screen for the current month, add/edit transaction, wallet list with balances, report for the month.
Done when: I can sign up, create a wallet, add five transactions across categories, and see correct balance and monthly totals after a reload.
Not in M0: Google sign-in, email verification and reset, credit wallets, transfers, debt, parent categories, events, participants, photos, budgets, other periods, dark or image themes, Vietnamese, offline, sync.

## 2. Next milestones (template)
Read AGENTS.md and docs/PLAN.md section <N>. Implement package <X.Y> only. Use design/screens/<files> as the visual spec. First write a short plan (files, schema changes, endpoints, tests), wait for approval, then implement with tests. Update docs/DECISIONS.md if you hit an open item.
Milestones: M1 personal domain on API and web (packages 1.1 to 1.9), M2 Android offline app and sync, M3 budgets, photos, exchange rates, M4 polish, Vietnamese, distribution and V1 release.

## 3. Review prompt (run after each task)
Review the diff against AGENTS.md and docs/PLAN.md. List rule violations (money as integers, soft delete, sync rules, out-of-scope code, hard-coded colors or strings), missing tests and anything that differs from design/screens. Do not change code; report only.
