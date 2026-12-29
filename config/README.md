# Settings for a store build

Copy `release.example.json` to `release.json` (git ignores it), fill in what you have, then build:

    flutter build appbundle --dart-define-from-file=config/release.json
    flutter build ipa --dart-define-from-file=config/release.json

Anything left empty stays off. The app works without it.

| Setting | Turns on | Where it comes from |
| --- | --- | --- |
| `SENTRY_DSN` | Crash reports | The Flutter project in Sentry |
| `FIREBASE_…` | Push notifications | Firebase console, project settings, one Android and one iOS app, both `com.krietas.app` |
| `KRIETAS_PASSKEYS` | Passkeys in the app | Set to `true` once krietas.com has `APPLE_TEAM_ID` and `ANDROID_CERT_SHA256` |
| `KRIETAS_ADMIN` | Admin pages in the app | Already `false` for store builds: admins are sent to krietas.com. Development builds keep them unless this is set |

Push also needs the APNs key uploaded in Firebase, and `FIREBASE_SERVICE_ACCOUNT_JSON` on the server.

## Android signing

Run `scripts/make-upload-key.sh` in a terminal. It asks for a password, makes the key in your home
folder and writes `android/key.properties` (git ignores it):

    storeFile=/full/path/to/upload-keystore.jks
    storePassword=…
    keyAlias=upload
    keyPassword=…

Without this file a release build is signed with the debug key, which Google Play refuses.

## Order

Deploy the server before you publish an app built from this version: the live connection now signs in
with a header, which older servers don't read.
