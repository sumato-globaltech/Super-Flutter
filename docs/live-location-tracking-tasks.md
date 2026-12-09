# Live Location Tracking — Tasks

Goal: `RouteMapView` can track the user's current location, call back every N metres (default 10 m), and share each point with the server. It should keep working when the app is minimised and when the phone is locked, on both Android and iOS. The user must be told exactly which permission to choose, and what will not work if they choose the wrong one.

Status: **approved 2026-12-09**. T6 is blocked until the backend has an endpoint (none exists in `dam` yet).

**Done when** (same as `TASKS.md`): `dart analyze` clean · `flutter test` green · verified in the running app on a real device · `graphify update .`

## Current state

- No location, permission or background packages in `pubspec.yaml`.
- `AndroidManifest.xml` only declares `INTERNET`. `Info.plist` has no location keys or background modes.
- Reusable today: `Utils.runExclusivePermission` (queue for permission prompts), `ConfirmSheet`, Dio plus `sf make api`, drift (offline queue), injectable services, map_forge `myLocationEnabled` / `TrackUserLocation` (blue dot, follow camera).
- Notifications: Firebase push only. The Android "sharing location" notification will come from the location package, so no extra notification package is needed.

## What the platforms allow

| App state | Android | iOS |
|---|---|---|
| Screen open | ✅ | ✅ |
| Minimised | ✅ with a permanent notification (foreground service) | ✅ with "Always" permission and the `location` background mode |
| Phone locked while tracking | ✅ | ✅ |
| Swiped away / killed | ⚠️ Only with an extra background service. Some Xiaomi, Oppo and Vivo phones still stop it unless battery optimisation is off for the app. | ❌ Not possible every 10 m. iOS stops location updates after a force-quit; it can only wake the app for "significant changes" (about every 500 m). |

On iOS the app must show: *"Live location stops if you close the app from the app switcher."*

## Packages

- `geolocator`: location stream with a distance filter, Android foreground-service notification, iOS background updates.
- `permission_handler`: precise/approximate location, "Always" location, notifications, opening app settings.
- Only for Android killed-state (T7): `flutter_background_service`, which is free but more code. The alternative, `flutter_background_geolocation` (Transistorsoft), needs a paid licence for Android release builds.

## Design

Tracking runs **only while the map screen is open** (Q2): `RouteMapView` starts it when mounted and stops it when disposed. Minimised and locked still work, because the screen stays mounted underneath.

```
RouteMapView (trackUserLocation: true) ──start/stop──▶ LocationTrackingService (core)
     ▲                                                     │ stream, 10 m filter
     └──────────── onUserLocationChanged ◀────────────────┘
                          │
                          └──▶ caller / LiveLocation API (one point per request, in-memory retry)

LocationPermissionService ─▶ LocationPermissionSheet (explains what to tap)
```

New `RouteMapView` options: `trackUserLocation`, `distanceFilterMeters` (default `10`), `onUserLocationChanged`, `followUser`, and a re-centre button. The same options are added to `RouteMapArgs` so they can be passed when navigating.

## Tasks

### T1 — Packages and platform setup ✅ done 2026-12-09
- [x] Add `geolocator` (^14.0.1) and `permission_handler` (^13.1.1)
- [x] Android permissions: `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`, `ACCESS_BACKGROUND_LOCATION`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS`, `WAKE_LOCK` (geolocator's plugin already declares its `location` foreground service)
- [x] `compileSdk` raised from 36 to 37 (required by `permission_handler_android`); `targetSdk` unchanged
- [x] iOS: `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`, `UIBackgroundModes` → `location`. The project uses Swift Package Manager (no Podfile), where `permission_handler` turns location on from these Info.plist keys; confirm on a device in T2.
- [x] Check: `development` debug APK and iOS debug (no codesign) both build; merged Android manifest contains every permission and the location service
- [x] No regressions: analyzer 23 issues (24 before), the 13 failing tests (dashboard, router redirect, app features order) fail identically on the previous commit

### T2 — `LocationPermissionService`
- [ ] Work out the exact state: location off · denied · permanently denied · "while using" only · approximate only · notifications blocked · fully granted
- [ ] Request in the right order (while-in-use → always → notifications), using `Utils.runExclusivePermission`
- [ ] Check: unit tests

### T3 — `LocationPermissionSheet` (reusable)
- [ ] Explanation shown before the system prompt (required by Google Play for background location)
- [ ] Tells the user which option to tap: "Allow all the time" (Android) / "Always" (iOS)
- [ ] For a wrong choice, says what will break, e.g. *"Only 'While using the app' was allowed, so your location can't be shared when the app is minimised or the phone is locked."*
- [ ] Separate messages for: location turned off, approximate only, notifications blocked, permanently denied
- [ ] **Open settings** button
- [ ] Check: widget tests

### T4 — `LocationTrackingService`
- [ ] `start(distanceFilterMeters, background)`, `stop()`, `Stream<TrackedLocation>` (lat, lng, accuracy, speed, heading, recorded time)
- [ ] Android: permanent notification ("Sharing live location"), wake lock
- [ ] iOS: background updates, blue background indicator, no automatic pausing
- [ ] Check: unit tests, plus on a device with the screen open, minimised and locked

### T5 — `RouteMapView` integration
- [ ] `trackUserLocation`, `distanceFilterMeters`, `onUserLocationChanged`, `followUser`, re-centre button
- [ ] Add the same options to `RouteMapArgs` / `RouteMapScreen`
- [ ] Check: run on a device

### T6 — Upload to the server
- [ ] **Blocked:** backend endpoint needed in `dam` (none exists yet)
- [ ] API via `sf make api -X POST`, one point per request
- [ ] Small in-memory retry queue while the screen is open (no drift table); auth token from the existing Dio client
- [ ] Check: tests, plus airplane-mode on/off on a device

### T7 — Android killed-state (skipped for now, Q3)
- [ ] Background service that keeps tracking and uploading after the app is swiped away
- [ ] "Stop sharing" action on the notification
- [ ] Battery-optimisation prompt with an explanation
- [ ] Check: swipe the app away on a real phone (including a Xiaomi or Samsung)

### T8 — Device testing
- [ ] Android 10 / 13 / 14 / 15 (one Xiaomi or Samsung), iOS 17 / 18
- [ ] Every app state: open, minimised, locked, killed
- [ ] Every wrong permission choice shows the right message
- [ ] Rough battery and accuracy check

## Store requirements

- Google Play: background-location declaration plus a short video showing the feature; foreground service type `location` declared in Play Console (Android 14+).
- Apple: App Review checks the reason given for "Always" location access.
- The explanation screen in T3 covers part of both.

## Open questions

- [x] **Q1 — Server API:** one point per request. Endpoint URL and body still needed; `dam` has no live-location route yet.
- [x] **Q2 — When does sharing run?** Only while the map screen is open.
- [x] **Q3 — Android killed-state:** skipped for now.
