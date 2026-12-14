# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

Connect Acd: a Flutter Telnet client used on Zebra handheld scanners. **Android only**: it ships through Google Play, and the iOS, macOS, web, Linux and Windows folders were removed. Package name is `connectacd` (imports use `package:connectacd/...`). The Android applicationId is `com.ibyt.connect_acd`. Code comments, UI strings, commit messages and docs are in Brazilian Portuguese. Keep new user-facing text in pt-BR.

## Documentation

- [README.md](README.md): the single user/maintainer doc page (features, dev setup, build/signing/CI, Google Play publishing, DataWedge testing, Android compatibility, troubleshooting, version history). Do not add new root-level `*.md` notes; extend the README section instead.
- [docs/TDD.md](docs/TDD.md): Technical Design Document (architecture, flows, Telnet protocol, licensing rules, persistence, decisions, known issues). **Read it before changing Telnet, licensing, DataWedge or persistence code, and update it in the same change** when a flow, rule, decision or known issue changes. Section 12 lists open known issues.

## Commands

```bash
flutter pub get
flutter run                                        # debug on attached device
flutter analyze                                    # lints: package:flutter_lints/flutter.yaml
flutter test                                       # all tests
flutter test test/license_service_test.dart        # one file
flutter test --plain-name "<test name>"            # one test by name
flutter build apk --release
flutter build appbundle --release                  # Play Store AAB
flutter build apk --dart-define=IBYT_LICENSE_CODE=XXXX-XXXX   # optional built-in license code
```

CI uses Flutter 3.35.2 and JDK 17 (`.github/workflows/dart.yml`); Dart SDK is `^3.8.1`. The Gradle build (Kotlin 2.1.0) fails on JDK 25 with an error that is only the Java version string, so use JDK 17 locally too.

## Versioning and release

- `version:` in `pubspec.yaml` (`name+build`) drives Android `versionName`/`versionCode`. Every Play Store upload needs a higher build number.
- Every push to `main` builds the APK and AAB, then deletes and recreates the GitHub release and tag `v<version>`. If you push without bumping the version, the existing release for that version is overwritten.
- Release signing reads `android/key.properties` (template: `android/key.properties.example`) or the `KEY_ALIAS`/`KEY_PASSWORD`/`STORE_PASSWORD`/`KEYSTORE_FILE` env vars. Without them the build falls back to debug signing. R8/ProGuard is on (`android/app/proguard-rules.pro`), and the mapping file is published with each release.
- `minSdk 24`, `targetSdk 36`.

## Architecture

**Startup flow:** `main.dart` sets up global error handling: `runZonedGuarded`, `FlutterError.onError`, and a `PlatformDispatcher` handler that swallows errors in release builds. It then shows `SplashScreen`. The splash starts `LicenseService.syncValidity()` in parallel and waits at most about 1s for it, then replaces itself with `HomeScreen`. The license is **not** enforced at app open. It is enforced in `HomeScreen._ensureLicensed()` when the user connects to a server, which opens `LicenseActivationScreen` if needed.

**State:** `provider` with two `ChangeNotifier`s:
- `ConnectionProvider`: CRUD for saved connections, backed by `DatabaseService`.
- `ConnectionManager`: a **singleton** registry of live `TelnetService` sessions. `ConnectAcdApp` calls `disconnectAllConnections()` on `AppLifecycleState.paused`, so minimizing the app always drops every Telnet session (intentional).

**Persistence:** `DatabaseService` uses sqflite (it still has a legacy SharedPreferences path for web behind `kIsWeb`, now dead code). The schema version is `_databaseVersion` (currently 3). Schema changes need a bump plus an `_onUpgrade` step, which rebuilds the table through a `*_new` copy.

**Telnet:** `TelnetService` wraps a raw `dart:io` `Socket`. The servers are TOTVS Protheus ADVPL (SIGAACD) screens, which use Windows-1252 and send IAC AYT (`ff f6`) many times per second. `TelnetProtocol` (same file, tested in `test/telnet_protocol_test.dart`) is a stateful parser that strips IAC commands across packet boundaries, answers option negotiation once per option (accepts server ECHO/SGA, offers SGA and TTYPE=`VT100`, refuses the rest), and decodes/encodes text as Windows-1252 in both directions. All writes, including credentials, must go through `TelnetProtocol.encode`, not `Socket.write` (which would send UTF-8). If credentials are set, it writes username and then password with `\r\n` after a 500 ms delay. `SocketConfig` applies TCP keep-alive through raw socket options. `TerminalScreen` renders with the `xterm` package (`Terminal`/`TerminalView`). It replaces the system keyboard with `widgets/custom_keyboard.dart`: the soft keyboard is hidden on purpose and focus is reclaimed, which is what the recent "up down" keyboard commits were about. It keeps the screen awake through `WakelockService`.

**Barcode scanning (Zebra DataWedge):** this is native Android code in `android/app/src/main/kotlin/com/ibyt/connect_acd/MainActivity.kt`. It creates and configures a DataWedge profile with intent output and keyboard output disabled, receives scan intents, and forwards barcodes to Dart over the `MethodChannel` named `com.symbol.datawedge.api`. `TerminalScreen` listens on that channel and also detects keyboard-wedge style fast keystroke bursts (`_barcodeBuffer` and a timer). Note: `DataWedgeTestService` / `DataWedgeValidationScreen` call a different channel (`com.ibyt.connect_acd/scanner`) that `MainActivity` does not register. Those calls fail silently. README section 6 describes manual device testing.

**Licensing (`services/license_service.dart`):** static class, unit-tested in `test/license_service_test.dart`. It POSTs `{api_key, code, device_uid, platform}` to `https://ibyt.com.br/api/license.php` and caches the answer in SharedPreferences (code, start/expiry dates, `licensed`, `status`, a generated device UUID). Design rules to preserve:
- `isLicenseValid()` uses only cached data. The server is queried only when the cached license is invalid, or within `serverCheckDays` (10) of expiry.
- 5xx responses, malformed responses and network errors never clear a cached license.
- A wrong code typed during `activate()` does not overwrite a saved valid license.
- A response with no `client` means the code was not found. A response without dates (e.g. a device in `pending` status) does not change the validity period.
- Tests inject `LicenseService.httpClient` (a `MockClient`) and `LicenseService.clock`, and call `resetForTesting()` plus `SharedPreferences.setMockInitialValues` between cases.

**Theme:** green/yellow Material 3 theme built in `main.dart` (`_buildJohnDeereTheme`).
