# health-tracker-app

Flutter app for **Health Tracker**: one codebase for the **web** (desktop and mobile browsers) and
**Android** (Play Store). It shows the data your Wear OS watch
([health-tracker-wearos](https://github.com/avijeet7/health-tracker-wearos)) uploads to the API
([health-tracker-api](https://github.com/avijeet7/health-tracker-api)).

Live: https://209-38-126-154.sslip.io

## What it does
- **Accounts**: sign up, log in (username or email), forgot/reset password, change password,
  delete account (required by Google Play), sign out.
- **Today dashboard**: Heart rate, Steps and Sleep cards, each shown **only when there is data** for it.
  Every other metric (distance, calories, floors, elevation, and any new type the watch starts sending)
  sits in a collapsed **More metrics** section, again only when it has data. Metrics with no data in the
  last 30 days are listed there by name, so nothing clutters the page.
- **Sleep** is derived from the watch's `USER_ACTIVITY` states: ASLEEP until the next non-ASLEEP state,
  counted on the day you wake up, naps under 20 minutes ignored.
- **Metric pages**: chart plus stats over 24 h / 7 / 30 / 90 days. Heart rate shows the average line with
  the min–max band; gaps where the watch sent nothing stay empty instead of being bridged.
- **Devices**: pair a watch with the 6-digit code it shows, see last sync, remove (revokes its token).
- Responsive: bottom navigation on phones, side rail on desktop. Light and dark themes.

## Layout
```
lib/
  api/        api_client.dart (HTTP + token storage), models.dart, session.dart (login state)
  metrics/    catalog.dart (known metrics, units, which are primary), dashboard_data.dart, sleep.dart
  screens/    auth, dashboard, metric detail, devices, account
  widgets/    app shell (nav), charts (fl_chart), common UI bits
web/          index.html, manifest, icons, privacy.html (static privacy policy, also used by Play)
deploy/       deploy-web.sh (manual deploy) and server/ (Caddy config + install script on the droplet)
```

## Security model
- **Web** is served from the same origin as the API, so it uses the API's HttpOnly, SameSite session
  cookie: no token is ever readable by JavaScript. Caddy sends a strict CSP (`default-src 'self'`,
  no CDNs, `wasm-unsafe-eval` only for CanvasKit), HSTS, `X-Frame-Options: DENY`.
- The web build is **fully self-hosted**: `--no-web-resources-cdn` bundles CanvasKit, and Roboto is
  bundled in `assets/fonts`, so visitors' browsers never contact Google's CDNs. Avoid characters outside
  Roboto (e.g. arrows) in UI text, or Flutter will try to fetch fallback fonts (blocked by the CSP).
- **Android** logs in with `client: app` and keeps the session token in the Android Keystore
  (`flutter_secure_storage`). Backups are disabled (`allowBackup=false`, data-extraction rules) so the
  token never leaves the device. Cleartext HTTP is disabled.
- **Watches** never use these credentials: they pair with a code and get their own revocable device token.

## Develop
```bash
flutter pub get
flutter analyze && flutter test
```
**Web against a local API**: the web app must be same-origin with the API (cookies). Build it and serve
`build/web` behind a proxy that forwards `/v1` to `go run .` (like Caddy does in production).

**Android against a local API** (emulator):
```bash
flutter run --dart-define=API_BASE=http://10.0.2.2:8080
```
(Plain http is allowed only in debug builds, via `android/app/src/debug/AndroidManifest.xml`; release
builds refuse cleartext traffic.)

## Deploy (web)
CI (`.github/workflows/ci.yml`) runs analyze, tests, a web build and an Android release build on every
PR and push. On `main` it uploads the web build to the droplet as the restricted `deploy` user, which can
only run `/usr/local/bin/healthtracker-install-web` (atomic swap, previous build kept in
`/srv/healthtracker-web.prev`). It needs these repo settings:

| Kind | Name | Value |
|---|---|---|
| secret | `DEPLOY_SSH_KEY` | private key from `G:\Projects\health-tracker\.secrets\app-ci-deploy_ed25519` |
| secret | `DEPLOY_KNOWN_HOSTS` | `ssh-keyscan -t ed25519 209.38.126.154` |
| secret | `DEPLOY_HOST` | `209.38.126.154` |
| secret | `PUBLIC_URL` | `https://209-38-126-154.sslip.io` |
| variable | `DEPLOY_ENABLED` | `true` |

Manual deploy from this machine: `deploy/deploy-web.sh`.

## Releasing to Google Play
The app shares the package name `com.avijeet.healthtracker` with the Wear OS app, so both live in one
Play listing. **Version codes must be unique across the two**: this app uses `101+` (the `+N` in
`pubspec.yaml`), the watch app `1–100`.

1. Bump `version:` in `pubspec.yaml` (e.g. `1.0.1+102`).
2. Build the signed bundle (the upload key stays outside the repo):
   ```powershell
   $env:HT_KEY_PROPERTIES = "G:\Projects\health-tracker\.secrets\key.properties"
   flutter build appbundle --release
   ```
3. Upload `build/app/outputs/bundle/release/app-release.aab` in Play Console.

Store listing text, the data-safety answers and the checklist are in [`store/PLAY_STORE.md`](store/PLAY_STORE.md).
