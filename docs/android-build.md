# Building for Android

## The normal way (recommended)

1. Install Godot 4.6.1 and its export templates (Editor > Manage Export Templates).
2. Install Java 17+ and the Android SDK with `platform-tools` and `build-tools`. Android Studio is the easiest way to get these.
3. Editor > Editor Settings > Export > Android: set the Java SDK path and Android SDK path. Godot creates a debug keystore automatically.
4. Project > Export > **Android** (the preset is in `export_presets.cfg`: arm64, package `com.signallost.lastnetwork`, immersive mode, `tests/` and `tools/` excluded). Choose Export Project.
5. For a release build, see **Release signing** below. Never commit keystores: `.gitignore` excludes them and CI's secret scan fails the build if one is committed.

## Command line

```
godot --headless --path . --export-debug "Android" build/signal_lost.apk
```

## Without the Android SDK (how the milestone APK was made)

The cloud build machine could not download the Android SDK, so the milestone APK was built this way:

1. Stub `adb` and `apksigner` scripts in a fake SDK folder set as the Android SDK path, so Godot's export check passes.
2. Export with `package/signed=false`.
3. Sign with `tools/android/v2sign.py`, a minimal APK Signature Scheme v2 signer (RSA-2048, SHA-256; needs `pip install cryptography`):
   ```
   python3 tools/android/v2sign.py build/signal_lost.apk build/signal_lost_debug.apk tools/android/key
   ```
   It creates a throwaway key in `tools/android/key/` (git-ignored) on first run.
4. Verify with `apksigtool verify` (`pip install apksigtool`).

Use the normal way for anything you distribute.

## Release signing

Distributable builds are signed with your own release key in CI, using the standard Android tools (`zipalign` + `apksigner`). The key never enters the repository.

1. Create the key once, on your own computer, and back it up somewhere safe (losing it means you can never update the app on Google Play):
   ```
   keytool -genkeypair -v -keystore signal-lost-release.jks -alias signal-lost \
     -keyalg RSA -keysize 4096 -validity 10000
   ```
2. Add four repository secrets (GitHub > Settings > Secrets and variables > Actions), for example with the GitHub CLI:
   ```
   base64 -w0 signal-lost-release.jks | gh secret set ANDROID_KEYSTORE_BASE64
   gh secret set ANDROID_KEYSTORE_PASSWORD
   gh secret set ANDROID_KEY_ALIAS --body signal-lost
   gh secret set ANDROID_KEY_PASSWORD
   ```
3. Push a version tag: `git tag v0.3.0 && git push origin v0.3.0`. The **Release APK** job exports the release template, sets `versionName` from the tag and `versionCode` from the run number, aligns, signs, verifies (`apksigner verify --print-certs`) and attaches the APK and its SHA-256 to a GitHub release. A manual run (Actions > CI > Run workflow > release) builds a `-rcN` APK as an artifact instead.

The job stops with a clear error if a secret is missing. The decoded keystore lives only in the runner's temp folder and is deleted right after signing. For Google Play, enable Play App Signing and upload with this key as the upload key; an AAB needs Godot's Gradle build (not set up yet).

The debug APK job keeps using a throwaway key generated per run.

## Device notes

- Minimum Android 7 (API 24), arm64.
- Use Low graphics quality on weak devices.
- The game autosaves when Android sends it to the background, drops any held touches, and returns to the pause menu.
- The back button opens or closes the pause menu and panels; on the main menu it exits.
- Testing on devices: [android-testing.md](android-testing.md).
