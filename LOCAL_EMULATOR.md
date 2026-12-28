# Local Development & Emulator Guide (Flutter)

All commands below assume you are in `flutter_app/`:

```bash
cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app"
```

## 1. macOS Desktop (Fastest Dev Loop)

```bash
flutter run -d macos
```

- Press **`r`** in the terminal for instant hot reload.
- Press **`R`** for hot restart, **`q`** to quit.
- Default window size is `440x880` (resizable for tablet/desktop testing).

---

## 2. Android Emulator (macOS)

### Launch the Emulator

List your installed AVDs (e.g. `Pixel7_API35`):

```bash
flutter emulators
```

Launch the emulator from the terminal:

```bash
flutter emulators --launch Pixel7_API35
```

*(Alternatively, launch directly via the Android SDK binary if `flutter emulators` doesn't list it:)*

```bash
~/Library/Android/sdk/emulator/emulator -avd Pixel7_API35 &
```

### Run the App on the Emulator (With Hot Reload)

Once the emulator finishes booting, confirm its device ID (usually `emulator-5554`) and launch:

```bash
flutter devices
flutter run -d emulator-5554
```

- Press **`r`** for hot reload, **`R`** for hot restart.

### Push a Real Backup JSON to the Emulator for Testing

To test importing a backup file inside the emulator's **Settings → App Data & Backup → Import Backup JSON**:

```bash
~/Library/Android/sdk/platform-tools/adb -s emulator-5554 push /path/to/your-backup.json /sdcard/Download/
```

---

## 3. Physical Android Phone (Push & Install for Testing)

### One-Time Phone Setup

1. On your phone, go to **Settings → About phone** and tap **Build number** 7 times to enable **Developer options**.
2. Go to **Settings → System → Developer options** and turn on **USB debugging** (or **Wireless debugging** if pushing over Wi-Fi).
3. Plug the phone into your Mac via USB and tap **Allow USB debugging** on the phone prompt.

*(For Wi-Fi instead of USB, enable **Wireless debugging** on the phone, tap **Pair device with pairing code**, then run:)*

```bash
~/Library/Android/sdk/platform-tools/adb pair <phone-ip>:<pair-port>
~/Library/Android/sdk/platform-tools/adb connect <phone-ip>:<connect-port>
```

### Option A: Live Debug Run (With Hot Reload)

Find your phone's device ID and launch directly:

```bash
flutter devices
flutter run -d <phone_device_id>
```

### Option B: Push a Standalone Release APK (Stays Installed After Unplugging)

Use this for actual gym-floor testing without staying tethered to your Mac:

```bash
# Build and install directly via Flutter
flutter run --release -d <phone_device_id>
```

Or build the APK and install it with `adb` (`-r` preserves your existing app data/database when updating):

```bash
flutter build apk --release
~/Library/Android/sdk/platform-tools/adb -s <phone_device_id> install -r build/app/outputs/flutter-apk/app-release.apk
```

---

## 4. Tests & Static Analysis

```bash
dart analyze
flutter test
```
