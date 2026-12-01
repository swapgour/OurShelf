# Getting OurShelf onto your iPhone without a Mac

The Dart code in `lib/` is already shared between Android and iOS — nothing
there changes per-platform. What's new is the `ios/` folder (native iOS
project) plus a GitHub Actions pipeline that builds and signs the app on a
macOS runner and uploads it to **TestFlight**, Apple's own beta-testing app.
Install TestFlight from the App Store on your iPhone; builds will show up
there the same way the APK shows up for Android, except TestFlight handles
install/updates for you.

Everything below is a one-time setup. After it's done, every push to `main`
that touches `lib/`, `ios/`, or `pubspec.yaml` automatically ships a new
TestFlight build — no Mac needed for any of it, including this first setup.

## 1. Apple Developer Program

You said you already have this ($99/year, developer.apple.com). Note your
**Team ID** (Membership page) — you'll need it below.

## 2. Register the App ID

In the [Apple Developer portal](https://developer.apple.com/account) →
**Certificates, Identifiers & Profiles** → **Identifiers** → **+**:
- Platform: iOS
- Bundle ID: explicit, `com.ourshelf.app` (must match exactly — this is the
  same identifier as the Android `applicationId`)
- Capabilities: enable **Push Notifications**

## 3. Create an App Store Connect record

In [App Store Connect](https://appstoreconnect.apple.com) → **Apps** → **+** →
**New App**:
- Platform: iOS
- Name: OurShelf (or whatever you'd like shown in TestFlight/App Store)
- Bundle ID: pick `com.ourshelf.app` from the dropdown (from step 2)
- SKU: anything unique, e.g. `ourshelf-ios`

You don't need to fill in store-listing details yet — TestFlight builds
don't require a finished listing.

## 4. App Store Connect API key (lets CI upload builds without your password)

App Store Connect → **Users and Access** → **Integrations** → **App Store
Connect API** → **+** (generate key):
- Access: App Manager
- Download the `.p8` file **once** (Apple won't let you re-download it)
- Note the **Key ID** and **Issuer ID** shown on that page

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
is already committed in this repo). The CI build will fail with a clear
"file not found" error until this is in place.

## 7. Certificate storage for `fastlane match` (one-time)

CI needs somewhere to keep your iOS signing certificate + provisioning
profile between runs so it doesn't regenerate them every build (which
Apple limits). The simplest option, used in `ios/fastlane/Matchfile`, is a
dedicated branch of this same repo:

1. Create a **GitHub Personal Access Token** (classic, `repo` scope) at
   github.com/settings/tokens — this lets `fastlane match` push the
   encrypted certs to a branch here.
2. Pick a passphrase to encrypt those certs with (anything strong — you'll
   only ever need to type it into GitHub's secret box, never again day to
   day).

You don't need to create the branch yourself — `fastlane match` creates
`ios-certificates` automatically on its first run and keeps everything on
it encrypted.

## 8. Add these GitHub Actions secrets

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

To base64-encode a file or string (PowerShell, on this machine):

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\AuthKey_XXXXXX.p8"))
```

```powershell
[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("your-username:ghp_yourtoken"))
```

## 9. Run it

Once steps 1–8 are done and `GoogleService-Info.plist` is committed, either
push a change to `main` under `lib/`, `ios/`, or `pubspec.yaml`, or trigger
it manually from the **Actions** tab → **iOS TestFlight** → **Run
workflow**. The first run takes longer (it creates your signing
certificate/profile via `match`); after that it's a normal CI build,
usually 10–15 minutes on a macOS runner.

When it succeeds, the build appears in App Store Connect → **TestFlight**
within a few minutes (Apple does its own automated processing first). From
there, add yourself as an internal tester (your own Apple ID, no App
Review needed for internal testers) and the build will show up in the
TestFlight app on your iPhone.

## Known gap: in-app purchases don't work on iOS yet

`lib/src/subscription/play_billing_service.dart` talks to Google Play
Billing directly and has no iOS equivalent — the subscription screen will
need a separate StoreKit-based implementation (via `in_app_purchase`'s
iOS backend) plus a new subscription product configured in App Store
Connect, and the server-side `verifyPurchase` call will need to handle
Apple's receipt format alongside Play's. Everything else in the app
(grocery lists, pantry, auth, push notifications, PDF export, etc.) is
expected to work once the steps above are done. This is a good candidate
for a separate follow-up task.
