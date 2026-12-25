# Android Build & Google Play Internal Testing Runbook

This guide covers building and signing **Queen of the Nile** (`com.quorfee.queenofthenile`) for Android sideloading (`.apk`) and Google Play Internal Testing (`.aab`).

## Prerequisites
- **Godot 4.x** (matching `project.godot`) + **Android Export Templates** installed via Editor → Manage Export Templates.
- **OpenJDK 17** (`JAVA_HOME` configured) and **Android SDK** (Platform API 35, Build-Tools 35.x, Command-line Tools).
- Configure SDK/JDK paths in Godot Editor Settings (`Export → Android`).

## 1. Create & Back Up the Release Keystore (Outside the Repo!)
Never commit `.keystore` or `.jks` files or `export_credentials.cfg` into Git. Back up the keystore in a secure vault — losing it blocks future Play Store updates.

```bash
keytool -genkeypair -v \
  -keystore "$HOME/secure-keys/queen-of-the-nile-upload.keystore" \
  -alias quorfee \
  -keyalg RSA -keysize 4096 -validity 10000
```

## 2. Export a Debug APK (Local Sideload Test)
```bash
./scripts/export_android.sh debug
adb install -r build/android/queen-of-the-nile-debug.apk
```

## 3. Export a Signed Google Play App Bundle (`.aab`)
```bash
ANDROID_KEYSTORE_PATH="$HOME/secure-keys/queen-of-the-nile-upload.keystore" \
ANDROID_KEYSTORE_USER="quorfee" \
ANDROID_KEYSTORE_PASSWORD="<your-keystore-password>" \
./scripts/export_android.sh release
```

The script writes a temporary gitignored `export_credentials.cfg`, exports `build/android/queen-of-the-nile-release.aab` (`arm64-v8a` + `armeabi-v7a`, min SDK 24, target SDK 35), and deletes the temporary credentials file on exit.

## 4. Google Play Internal Testing Checklist
1. Opt in to **Play App Signing** in Google Play Console.
2. Upload `build/android/queen-of-the-nile-release.aab` to the **Internal testing** track.
3. Verify offline-first launch in Airplane Mode (Story Mode, 12-deity draft, portrait & landscape rotation, pinch-to-zoom, local auto-save & resume).
4. Check phone layout in both orientations: every button stays on screen, dialogues step with Next / Finish without scrolling, and the +, − and Fit buttons zoom the map. `UiScale` sets the logical size from screen density, and `tests/test_ui_smoke.gd` covers five screen sizes.
5. When enabling optional Play Billing SKUs, install the official `GodotGooglePlayBilling` Android plugin — [`GooglePlayStoreAdapter`](../sim/adapters/google_play_store_adapter.gd) binds to it automatically and falls back cleanly when offline.
