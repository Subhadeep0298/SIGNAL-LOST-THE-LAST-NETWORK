# Building for Android

## The normal way (recommended)

1. Install Godot 4.6.1 and its export templates (Editor > Manage Export Templates).
2. Install Java 17+ and the Android SDK with `platform-tools` and `build-tools`. Android Studio is the easiest way to get these.
3. Editor > Editor Settings > Export > Android: set the Java SDK path and Android SDK path. Godot creates a debug keystore automatically.
4. Project > Export > **Android** (the preset is in `export_presets.cfg`: arm64, package `com.signallost.lastnetwork`, immersive mode, `tests/` and `tools/` excluded). Choose Export Project.
5. For a release build, create a release keystore and set it in the preset. Never commit keystores. `.gitignore` already excludes them.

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

## Device notes

- Minimum Android 7 (API 24), arm64.
- Use Low graphics quality on weak devices.
- The game autosaves when Android sends it to the background.
