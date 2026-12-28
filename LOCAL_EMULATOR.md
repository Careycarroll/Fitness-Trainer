# Local Development & Emulator Guide (Flutter)

## macOS Desktop (Fastest Dev Loop)

```bash
cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app"
flutter run -d macos
```

- Press **`r`** in the terminal for instant hot reload.
- Press **`R`** for hot restart.
- Default window size is `440x880` (resizable for tablet/desktop testing).

## Android Emulator / USB Device

```bash
cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app"
flutter devices
flutter run -d <device_id>
```

## Tests & Static Analysis

```bash
cd "/Users/careycarroll/Github Projects/Fitness-Trainer/flutter_app"
flutter analyze
flutter test
```
