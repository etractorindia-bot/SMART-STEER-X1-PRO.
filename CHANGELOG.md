# Changelog

## 10.19.0-dev.1 (build 36)
* Review saved phone GPS tracks offline with pinch zoom and per-track CSV export.
* Break the line and distance calculation on pause or a GPS gap over 10 seconds.
  Older logs have no break metadata and display as a single section.
* Prompt before discarding unsaved recordings. Keep drafts after a failed save.
* Added English, Marathi and Hindi controls. No database migration, automatic
  uploads or steering commands. This is a development build.

## 10.18.0-dev.1 (build 35)
* Review local field estimates in acres, hectares and square metres, with the
  closed perimeter in metres. Added English, Hindi and Marathi field controls.
* Reject future timestamps and repeated corners. Recheck each GPS point at tap
  time. Recalculate polygon validity only when the boundary changes.
* Ask before discarding unsaved boundary edits on back, reset or field open.
  Existing local records and their format are unchanged.
* Development testing only. Steering remains disabled.

## 10.17.0 (build 34)
* Includes the 10.17 diagnostic integrity, field restore and localization work.
* Banner and website describe the app as field planning and simulation.
* Delete your account and its cloud data in the app or at `/delete-account`.
* Privacy policy in the app and at `/privacy`.
* A push to a side branch no longer deploys the live website or database rules.
* Release builds are signed with a private key from GitHub secrets, and stop if
  the key or the Firebase settings are missing.
* Targets Android 16 (API 36), as Google Play requires.
* Dependency versions are locked in `pubspec.lock`.

## 8.3.0 (build 13)
* New vector logo: launcher icons (adaptive, round, themed monochrome), in-app logo and splash.
* Website favicon, touch icon and link-preview image.

## 8.2.0 (build 12)
* App in English, हिंदी and मराठी (menu ⋮ → Language).
* Remembers the last field setup and field name between launches.
* Cab HUD (pass, turn-in distance), pinch-zoom map, field-complete dialog.
* Phone layout: setup panel hidden by default; turns kept in view; default headland 10 m.
* Stable signing key: future APKs install over this one without uninstalling.

## 8.1.0 (build 11)
* X1 PRO Cloud: Firebase backend with role-based security rules (admin, dealer, operator).
* App: account sign-in, licence activation, save/load fields, live telemetry, job reports.
* Website: product page with enquiry form; dashboard with live fleet, jobs (CSV),
  fields, licences, users and enquiries.
* CI: web build + Firebase deploy; APK built with cloud settings from GitHub secrets.

## 8.0.0 (build 10)
* Rewritten into modules (config, planner, simulation, UI) with unit tests.
* Real headland turns: U-turn or bulb (omega) turn from the min. turning radius;
  headland-fit check. Previously the marker jumped between passes.
* Passes spread evenly edge to edge (no overshoot past the last pass).
* Field drawn to scale with auto-rotation, worked swaths at implement width,
  tractor with heading and implement bar.
* Speed slider, simulation rate, time remaining, worked area in ac/ha.
* Per-field validation messages; "values changed" hint; restore defaults.
* Single Start/Pause/Resume button; auto-pause in background.
* Full-screen, keep-screen-on; tap-to-skip splash with fade.
* Fixed CI: Kotlin build failure caused by the `in.robotrac` package name;
  CI now also runs tests and builds a release APK.

## 7.2.0 (build 9)
* Field acreage, running status, pause/resume, clipboard report.
