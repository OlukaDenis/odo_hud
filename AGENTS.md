# OdoHUD — Project Architecture & Engineering Rules

OdoHUD (`odo_hud`, package `com.dennytech.odohud`) is a Flutter (Dart 3+) GPS telemetry odometer and Head-Up Display (HUD) mobile app for cars and motorbikes, with rich Android native integrations.

## Tech Stack
- **UI & Routing:** Flutter Material 3 (AMOLED dark-first), `go_router` (`lib/routing/app_router.dart`), `google_maps_flutter`, `google_fonts`, `wakelock_plus`
- **State Management:** Riverpod (`flutter_riverpod` `StateNotifierProvider` / `Provider` / `StreamProvider`)
- **Local Persistence:**
  - **Isar (`lib/data/database/isar_service.dart`):** Singleton records (`id = 1`) for `TelemetryRecord` and `ThemeConfigRecord`, plus auto-increment `TripRecord` collection.
  - **SharedPreferences:** `onboarding_completed` mirror, `RideModeNotifier` profiles, `SpeedCalibrationNotifier`, `floatingHudProvider`, `speedFontScaleProvider`, `mapThemeProvider`, `dashboardTourProvider`.
- **Sensors & Background:** `geolocator`, `flutter_compass`, `battery_plus`, `flutter_foreground_task`, `permission_handler`, `geocoding`

## Navigation & App Lifecycle
- Entry: `lib/main.dart` (`OdoHudApp` implements `WidgetsBindingObserver`).
  - On `paused`/`hidden` while recording + floating HUD enabled + overlay permission granted -> shows Android floating HUD pill via `NativeHudService`.
  - On `resumed` -> hides floating HUD pill.
- Routes (`lib/routing/app_router.dart`):
  - `/` -> `SplashScreen`
  - `/onboarding?step=N` -> 4-step permission & OEM battery exemption wizard (redirected automatically if onboarding incomplete or essential location permission missing)
  - `/dashboard` -> `MainShellScreen` (3-tab `IndexedStack`: `HUD`, `Trips`, `Settings`; bottom nav hides in landscape)
  - `/fullscreen-dashboard` -> `FullscreenDashboardScreen`
  - `/settings` (`units`, `display`, `about`, `privacy-policy`), `/permissions`
  - `/history` (`all`, `detail`, `route-map`, `share` — detail/map/share take `TripRecord` via `state.extra`)

## Core Telemetry & Trip Recording Pipeline
- **GPS Stream (`lib/services/location_service.dart`):**
  - Android: `LocationAccuracy.bestForNavigation`, `distanceFilter: 0`, `intervalDuration: 250ms`. iOS: `ActivityType.automotiveNavigation`.
  - GPS Lock requires `0 < accuracy <= 20.0m` (`AppConstants.maxAcceptableGpsAccuracyMeters`).
  - Stationary noise gate clamps speed to `0.0` below `0.8 km/h` (`0.222222 m/s`), with takeoff acceleration assist and max plausible jump rejection (`<= 150 m/s`).
- **Telemetry Orchestrator (`lib/providers/telemetry_provider.dart`):**
  - GPS stream and timers stay **paused when idle**; only lightweight battery/compass sensors run until `startTripRecording()` is called.
  - Combines raw GPS speed with `SpeedCalibrationConfig` (`displaySpeedKmh`/`displaySpeedMph`), `RideModeState` (`car` vs `motorbike` independent thresholds & max gauge scale), and `HudTheme`.
  - Records GPS breadcrumbs via `RoutePointFilter` (regardless of active skin), increments `segmentIndex` on pause/resume to prevent teleport lines, reverse-geocodes start/pause/resume/stop events via `GeocodingService`, and flushes `TelemetryRecord` to Isar every 5s.
  - Pushes throttled (~900ms) telemetry snapshots to Android native notification, home widget, and floating overlay; pushes idle odometer/last-trip snapshot when stopped.

## UI Features & Skins
- **4 Speedometer Skins (`lib/models/speed_display_skin.dart`):** `digital`, `classic`, `cockpit`, `map` (live Google Maps with speed-colored polylines built by `RoutePolylineBuilder`).
- **HUD Mirroring:** `Matrix4.diagonal3Values(-1.0, 1.0, 1.0)` on `DashboardScreen`.
- **Responsive Layouts:** `DashboardPortraitLayout` vs `DashboardLandscapeLayout` (50/50 split).
- **Dashboard Tour:** Interactive spotlight overlay (`DashboardTourOverlay` + `dashboardTourProvider`).

## Background Job Queue & CSV Backup
- `lib/services/app_job_queue.dart` (`AppJobQueue`): FIFO queue offloading RFC-4180 CSV encoding/parsing (`TripCsvService`) to `Isolate.run` using plain DTO maps, deduplicating imported trips by `(startTimeMs, distanceKm)`, saving exports to `Downloads/OdoHUD/` via MediaStore, and posting native progress/complete notifications.

## Android Native Bridge (`com.dennytech.odohud/native_hud`)
- Dart side: `lib/services/native_hud_service.dart` (no-ops safely on non-Android).
- Kotlin side (`android/app/src/main/kotlin/com/dennytech/odohud/`):
  - `MainActivity.kt` — MethodChannel dispatcher
  - `HudOverlayService.kt` — Draggable floating HUD pill (`SYSTEM_ALERT_WINDOW`)
  - `HudTripForegroundService.kt` — Ongoing trip foreground service & custom notification
  - `OdoHudWidgetProvider.kt` — 4x2 home-screen AppWidget
  - `HudNotificationHelper.kt` — Job progress/complete notifications + MediaStore CSV (`Downloads/OdoHUD/`) & PNG (`Pictures/OdoHUD/`) exports

## Invariants & Conventions
- **Serialized Isar Writes:** Always write through `IsarService` (`_enqueueWrite`) to avoid concurrent write transaction collisions.
- **Isar Codegen:** After modifying `@collection` models in `lib/data/models/`, run `dart run build_runner build --delete-conflicting-outputs`.
- **Cloning Theme State:** `ThemeConfigNotifier` clones `ThemeConfigRecord` on every mutation and debounces Isar writes (150–250ms) so Riverpod detects state changes cleanly.
- **No Secrets in VCS:** Never commit `android/key.properties`, `*.jks`, `*.keystore`, or `MAPS_API_KEY`.

## Build, Test & Release Commands
- **Analyze (CI gate):** `flutter analyze --no-fatal-infos`
- **Tests (CI gate):** `flutter test` (unit tests in `test/unit/`, widget tests in `test/widget/`)
- **Codegen:** `dart run build_runner build --delete-conflicting-outputs`
- **Version Bump:** `dart run tool/bump_version.dart [major|minor|patch|build] [--dry-run] [--commit] [--tag]`
- **CI/CD:** GitHub Actions (`.github/workflows/ci.yml`, `deploy-firebase.yml`) and Codemagic (`codemagic.yaml`).
