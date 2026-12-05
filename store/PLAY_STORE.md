# Google Play release kit

Everything needed to fill in Play Console for **Health Tracker** (`com.avijeet.healthtracker`).
The phone app (this repo, version codes 101+) and the Wear OS app (health-tracker-wearos, 1–100)
share one listing.

## Before the first release
1. Create the app in Play Console: name "Health Tracker", app (not game), free.
2. **Play App Signing**: accept it (default). Upload the first bundle signed with the upload key in
   `G:\Projects\health-tracker\.secrets\upload-keystore.jks`. Keep a backup of `.secrets\` somewhere
   safe (password manager / encrypted USB). Lose it and you need Google support to reset the upload key.
3. **Personal developer accounts created after Nov 2023** must run a **closed test with at least 12
   testers for 14 days in a row** before production access is granted. Plan for that: create a closed
   testing track, add testers by email or Google Group, and keep them opted in for 14 days.
4. Add the **Wear OS form factor** (Advanced settings, Form factors) and upload the watch bundle to the
   Wear OS track once the phone app exists in the listing.

## Store listing
**App name**: Health Tracker

**Short description** (80 chars max):
> See heart rate, sleep and steps from your Wear OS watch, on your phone and the web.

**Full description**:
> Health Tracker shows the health data recorded by your Wear OS watch in a clean, simple dashboard.
>
> • Heart rate: latest reading, today's range and trends over 7, 30 and 90 days
> • Sleep: how long you slept each night
> • Steps: today's count and daily history
> • More metrics (distance, calories, floors, elevation) appear only when your watch records them
>
> Pair your watch with a 6-digit code. Each watch gets its own key, which you can revoke at any time.
> Your data is also available in any desktop browser.
>
> No ads. No trackers. Your data is never sold or shared. Delete your account and all data from
> inside the app whenever you like.
>
> Requires the Health Tracker app on a Wear OS watch (Wear OS 6 or newer).

**Category**: Health & Fitness. **Tags**: health tracking, heart rate, sleep tracking, steps.

**Contact email**: breakthetech7@gmail.com. **Website**: https://209-38-126-154.sslip.io

**Privacy policy URL**: https://209-38-126-154.sslip.io/privacy.html

### Graphics
| Asset | Size | Source |
|---|---|---|
| App icon | 512×512 PNG | `store/icon-512.png` |
| Feature graphic | 1024×500 PNG | `store/feature-graphic.png` |
| Phone screenshots | 2–8, 1080×2400-ish | take from a release build on the Pixel_9_API_36 emulator (`adb exec-out screencap -p > shot.png`) |
| Wear OS screenshots | at least 1, 384×384 round | from the Wear_OS_6_Large_Round emulator |

## App content answers
- **Privacy policy**: URL above.
- **Ads**: No ads.
- **Sign in details** (formerly "App access"): Yes, parts are restricted (login, and pairing on another
  device). Reviewer account `playreview` on production has 30 days of made-up sample data and a "Demo
  watch"; its credentials are in `G:\Projects\health-tracker\.secrets\play-reviewer.txt` (never in the
  repo). The seeded data ends on the day it was created, so top it up before each review. Instructions
  text: log in on the phone app or the website; to test the watch, open it for a 6-digit code and enter it
  under Devices, Pair a watch.
- **Content rating**: questionnaire, category "All other app types"; no violence, sexual content,
  language, controlled substances or gambling; no user-to-user interaction, no location sharing, no
  digital purchases. Expected rating: Everyone / PEGI 3.
- **Target audience**: 18+ (simplest; avoids the Families policy).
- **News app**: No. **COVID-19 contact tracing**: No. **Government app**: No.
- **Financial features**: None.
- **Health apps declaration**: select "Fitness / activity tracking" and "Sleep tracking" (and heart rate
  monitoring if listed). Not a medical device; it does not diagnose or treat.
- **Health Connect**: not used (v1).

### Data safety
Data is sent over HTTPS (encrypted in transit). Account creation: username and password. Users can
request deletion: **Account, Delete account** in the app or on the website removes the account and all
its data immediately; delete-account URL for the form: https://209-38-126-154.sslip.io/privacy.html
(explains the steps, and the email contact for people who can't sign in). Nothing is shared with third
parties, nothing is processed only ephemerally, and nothing is collected for ads or analytics.

| Data type (Play category) | Collected | Shared | Optional? | Purpose |
|---|---|---|---|---|
| Personal info: Email address | Yes | No | Required (signup asks for it; used for password reset) | Account management |
| Personal info: User IDs (username) | Yes | No | Required | Account management |
| Health and fitness: Health info (heart rate, sleep) | Yes | No | Required | App functionality |
| Health and fitness: Fitness info (steps, distance, calories, floors) | Yes | No | Required | App functionality |
| Device or other IDs (watch pairing ID / model name) | Yes | No | Required | App functionality, security |

Not collected: location, contacts, photos, files, messages, financial info, app activity analytics,
crash logs, advertising ID. Passwords are stored only as bcrypt hashes.

## Release checklist
- [ ] `pubspec.yaml` version bumped (`1.0.X+1NN`), unique across phone and watch
- [ ] `flutter analyze && flutter test` clean
- [ ] Signed bundle built with `HT_KEY_PROPERTIES` (see README); check with
      `keytool -printcert -jarfile app-release.aab` that the SHA-256 matches the upload key
      (BA:22:7A:08:...:9B:F1)
- [ ] Smoke-tested the release build against production on a device or emulator
- [ ] Release notes written
- [ ] Uploaded to the closed testing track first, then promoted to production
