# Getting OurShelf onto your iPhone without a Mac

The Dart code in `lib/` is already shared between Android and iOS — nothing
there changes per-platform. What's new is the `ios/` folder (native iOS
project) plus a GitHub Actions pipeline that builds and signs the app on a
macOS runner, for two situations:

- **Right now, while you're still developing:** every push to `main` builds
  an **ad-hoc** signed app and sends it to **Firebase App Distribution**.
  You get an email with an install link — open it in Safari on your iPhone,
  tap Install, done. No App Store Connect, no App Review, no TestFlight app
  needed. This is the iOS equivalent of sideloading the Android APK.
- **Later, once you're ready to prepare an actual App Store release:** a
  separate, manually-triggered workflow builds for **TestFlight** instead.
  You don't need to touch this yet — see the very end of this doc.

Apple's one unavoidable rule for installing outside the App Store: the app
must be signed, and an **ad-hoc** signed build only installs on iPhones
whose unique device ID (UDID) was registered with Apple *before* signing.
That's a one-time, 2-minute step per iPhone (step 3 below) — after that,
every future build just works on that phone.

Everything below is a one-time setup. After it's done, pushing to `main`
automatically ships a new installable build to your iPhone — no Mac needed
for any of it, including this setup.

## 1. Apple Developer Program

You already have this ($99/year, developer.apple.com). Note your **Team
ID** (Membership page) — you'll need it below.

## 2. Register the App ID

[Apple Developer portal](https://developer.apple.com/account) →
**Certificates, Identifiers & Profiles** → **Identifiers** → **+**:
- Platform: iOS
- Bundle ID: explicit, `com.ourshelf.app` (matches the Android
  `applicationId`, so this is the same app across both platforms)
- Capabilities: enable **Push Notifications**

## 3. Register your iPhone's UDID

Without a Mac, the easiest way to find your iPhone's UDID is from the
iPhone itself:
1. Open **Safari on the iPhone** and go to a UDID-profile site such as
   `https://get.udid.io` (or similar — any site that generates a UDID
   profile works the same way).
2. Follow its prompt to install the small configuration profile it
   generates — this is just a way of reading the device's own UDID, it
   doesn't change anything else.
3. It will show (or email you) the UDID — a string like
   `00008030-001A2B3C4D5E6F7G`.

Add it to [ios/fastlane/devices.txt](../ios/fastlane/devices.txt) — tab-separated, one line per phone:

```
Device ID	Device Name
00008030-001A2B3C4D5E6F7G	Swapnil's iPhone
```

Commit that file (it's just device identifiers, not secret). The CI pipeline
registers any new UDIDs in this file with Apple automatically on every run.

## 4. App Store Connect API key (lets CI sign builds without your password)

[App Store Connect](https://appstoreconnect.apple.com) → **Users and
Access** → **Integrations** → **App Store Connect API** → **+** (generate
key):
- Access: App Manager
- Download the `.p8` file **once** (Apple won't let you re-download it)
- Note the **Key ID** and **Issuer ID** shown on that page

(This key is also what lets `fastlane match` create your signing
certificate and ad-hoc provisioning profile automatically — no separate
Developer Portal login needed in CI.)

## 5. APNs key for push notifications

Apple Developer portal → **Certificates, Identifiers & Profiles** → **Keys**
→ **+**:
- Enable **Apple Push Notifications service (APNs)**
- Download the `.p8` key, note its **Key ID**

Then in the [Firebase console](https://console.firebase.google.com) →
project `ourshelf-de6b0` → gear icon → **Project settings** → **Cloud
Messaging** → **Apple app configuration** → upload that `.p8`, Key ID, and
your Apple Team ID.

## 6. Register the iOS app in Firebase and get `GoogleService-Info.plist`

Firebase console → project `ourshelf-de6b0` → gear icon → **Project
settings** → scroll to "Your apps" → **Add app** → iOS:
- Bundle ID: `com.ourshelf.app`
- Download the generated `GoogleService-Info.plist`

Send me that file (or paste its contents) and I'll commit it to
`ios/Runner/GoogleService-Info.plist` — the Xcode project is already wired
to bundle it (same convention as `android/app/google-services.json`, which
is already committed in this repo). The build will fail with a clear "file
not found" error until this is in place.

While you're on that app's settings page, also copy its **App ID** (looks
like `1:982511618078:ios:abcdef1234567890`, *not* the bundle ID) — you'll
need it for step 8.

## 7. Certificate storage for `fastlane match` (one-time)

CI needs somewhere to keep your iOS signing certificate + ad-hoc
provisioning profile between runs so it doesn't regenerate them every build
(Apple limits how often you can do that). The simplest option, used in
`ios/fastlane/Matchfile`, is a dedicated branch of this same repo:

1. Create a **GitHub Personal Access Token** (classic, `repo` scope) at
   github.com/settings/tokens — this lets `fastlane match` push the
   encrypted certs to a branch here.
2. Pick a passphrase to encrypt those certs with (anything strong — you'll
   only ever need to type it into GitHub's secret box, never again day to
   day).

You don't need to create the branch yourself — `fastlane match` creates
`ios-certificates` automatically on its first run and keeps everything on
it encrypted.

## 8. Firebase App Distribution access for CI

This project already uses Firebase, so distribution piggybacks on the same
project — no new account. CI needs a token to act as you:

1. On any machine (this Windows machine is fine — just needs Node.js):
   ```powershell
   npm install -g firebase-tools
   firebase login:ci
   ```
   This opens a browser once for you to approve, then prints a token in
   the terminal. That's the `FIREBASE_TOKEN` secret below.
2. Firebase console → project `ourshelf-de6b0` → **Release & Monitor** →
   **App Distribution** → **Testers & Groups** → create a group named
   `testers` and add your own email (the one tied to the Apple ID you'll
   use to accept the install).

## 9. Add these GitHub Actions secrets

In the `swapgour/OurShelf` repo → **Settings** → **Secrets and variables**
→ **Actions** → **New repository secret**, add:

| Secret | Value |
|---|---|
| `ASC_KEY_ID` | Key ID from step 4 |
| `ASC_ISSUER_ID` | Issuer ID from step 4 |
| `ASC_KEY_CONTENT` | base64 of the `.p8` from step 4 — see command below |
| `APPLE_TEAM_ID` | Your Team ID from step 1 |
| `MATCH_PASSWORD` | The passphrase you picked in step 7 |
| `MATCH_GIT_URL` | `https://github.com/swapgour/OurShelf.git` |
| `MATCH_GIT_BASIC_AUTHORIZATION` | base64 of `your-github-username:your-PAT-from-step-7` |
| `FIREBASE_TOKEN` | The token `firebase login:ci` printed in step 8 |
| `FIREBASE_IOS_APP_ID` | The Firebase App ID from step 6 (the `1:...:ios:...` one) |

To base64-encode a file or string (PowerShell, on this machine):

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\AuthKey_XXXXXX.p8"))
```

```powershell
[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("your-username:ghp_yourtoken"))
```

## 10. Run it

Once steps 1–9 are done and `GoogleService-Info.plist` is committed, either
push a change to `main` under `lib/`, `ios/`, or `pubspec.yaml`, or trigger
it manually from the **Actions** tab → **iOS Test Install** → **Run
workflow**. The first run takes longer (it creates your signing
certificate/profile via `match`); after that it's a normal CI build,
usually 10–15 minutes on a macOS runner.

When it finishes, Firebase emails the testers group (you) a link. Open that
link in Safari **on the iPhone itself**, tap **Install**. The first time,
iOS will refuse to open the app until you go to **Settings → General →
VPN & Device Management** and trust the developer certificate — a one-time
step per device, same idea as Android's "install from unknown sources."

## Later: moving toward the App Store

When the app is ready and you want to prepare a real release, the **iOS
TestFlight** workflow (manually triggered from the Actions tab) builds an
App Store-signed build and uploads it to TestFlight instead. That needs two
more things you don't need yet: a "New App" record in App Store Connect,
and adding yourself as an internal tester there. Ask when you're ready and
I'll walk through that part.

## Known gap: in-app purchases don't work on iOS yet

`lib/src/subscription/play_billing_service.dart` talks to Google Play
Billing directly and has no iOS equivalent — the subscription screen will
need a separate StoreKit-based implementation (via `in_app_purchase`'s iOS
backend) plus a new subscription product configured in App Store Connect,
and the server-side `verifyPurchase` call will need to handle Apple's
receipt format alongside Play's. Everything else in the app (grocery
lists, pantry, auth, push notifications, PDF export, etc.) is expected to
work once the steps above are done. Good candidate for a separate
follow-up task once you're testing on iOS.
