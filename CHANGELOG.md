# Changelog

## 8.4.0 (build 14) — development candidate
* Simulation state and numeric input guards; exact pass/turn timing.
* Runtime field validation; immutable pass list and faster pass lookup.
* Compact portrait layout and pending-plan guidance; headland warning stays visible in mission controls.
* Cloud device/job records and dashboard now explicitly indicate simulated data; CSV formula protection.
* Public APK branch force-push removed; development APK remains in Actions artifacts.
* Firmware and mechanical CAD unchanged; real steering remains disconnected from tablet app.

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
