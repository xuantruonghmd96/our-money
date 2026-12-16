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
