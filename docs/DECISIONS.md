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
