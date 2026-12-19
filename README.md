# ROBOTRAC — RT Smart Steer X1 PRO · V8.1

Android tablet/phone app (Flutter) for planning and simulating AB-line field
coverage for ROBOTRAC tractors. **Simulation only — no GNSS input and no
steering output.**

## Three parts in this repository

| Part | Folder | What it is |
|---|---|---|
| **Tractor app** | `lib/` | Flutter Android app: planner, simulator, cloud sync |
| **Website + dashboard** | `web/` | React site: public product page, owner/dealer/admin dashboard |
| **Backend** | `firestore.rules`, `firebase.json` | Firebase Auth + Firestore (free Spark plan) |

**First-time cloud setup: see [SETUP.md](SETUP.md).**

### Cloud features
* Accounts for **admins, dealers and operators**, with role-based security rules.
* **Licence keys** per kit — one key activates one tablet; admin can reset/revoke.
* **Live fleet** — every tractor's progress, pass, speed and position on a mini map.
* **Jobs & reports** — each run saved with its report; CSV export.
* **Fields** — save on the tablet or the web, load on any tractor.
* **Enquiries** — the website's demo/dealer form lands in the dashboard.

## What the tractor app does

* **Field setup** — length, width, implement width, headland, overlap and the
  tractor's minimum turning radius, with per-field validation messages.
* **Coverage planner** — straight AB passes spread evenly edge to edge, joined
  by real headland turns:
  * **U-turn** when pass spacing allows the turning radius,
  * **bulb (omega) turn** when passes are closer than the turning circle.
  * Headland check tells you if turns (plus half the implement) fit the
    headland, and the headland needed if not.
* **Live map** — field drawn to scale (auto-rotated to fill the screen), worked
  swaths painted at true implement width, active guidance line, tractor with
  implement bar (green = working, grey = raised in turns).
* **Mission panel** — progress & pass number, live speed, field/worked area in
  acres and hectares, distance, time remaining at the set speed (turns run at
  60 %), speed slider, 1×/5×/20×/60× simulation rate, start/pause/resume/reset.
* **Mission report** copied to the clipboard (paste into WhatsApp/email).
* Landscape, full-screen, screen kept on, auto-pause when the app goes to the
  background, branded splash (tap to skip).

## Build the APK (no Flutter install needed)

1. Create a private GitHub repository and upload **everything in this folder,
   including the hidden `.github` folder**.
2. Open **Actions → Android APK → Run workflow** (it also runs on every push).
3. When it finishes (~6–8 min), download the artifact
   **rt-smart-steer-x1-pro-v8**. It contains:
   * `app-release.apk` — install this one (smaller, faster),
   * `app-debug.apk` — for troubleshooting.
4. On the phone/tablet allow "Install unknown apps" for your file manager and
   open the APK.

The workflow generates the Android project, applies the ROBOTRAC launcher icons
and app name, installs a `MainActivity` that keeps the screen on, then runs
`flutter analyze`, the unit tests and both builds.

> CI signs APKs with the repository's stable debug key so reinstalling an
> update keeps the same signature. Before publishing on Google Play, create
> your own upload keystore and configure signing.

## Build locally

```bash
flutter create --platforms=android --org in.robotrac --project-name steer .
sed -i 's/^    namespace = .*/    namespace = "com.robotrac.steer"/' android/app/build.gradle.kts
git checkout -- lib pubspec.yaml analysis_options.yaml   # or restore from backup
rm -f test/widget_test.dart
cp -r branding/mipmap-* android/app/src/main/res/
cp ci/MainActivity.kt android/app/src/main/kotlin/in/robotrac/steer/MainActivity.kt
# set android:label="RT Smart Steer X1 PRO" in android/app/src/main/AndroidManifest.xml
python3 ci/apply_signing.py
flutter pub get && flutter analyze && flutter test && flutter build apk --release
```

The app's Android application ID remains `in.robotrac.steer`. Android's
Gradle namespace must instead use a valid Java package identifier, so the
generated namespace is changed to `com.robotrac.steer`. The Kotlin package
still escapes the keyword as ``package `in`.robotrac.steer`` in
`ci/MainActivity.kt`.

## Project layout

```
lib/main.dart                              app entry, orientation, theme
lib/src/models/field_config.dart           inputs + validation
lib/src/planning/coverage_planner.dart     passes, U/omega turns, pose lookup
lib/src/simulation/simulation_controller.dart  virtual tractor, timing
lib/src/ui/                                screens, painters, widgets
test/coverage_planner_test.dart            planner + simulation unit tests
ci/MainActivity.kt                         keep-screen-on activity
branding/, assets/                         icons, logo, splash
```

## Website development

```bash
cd web && cp .env.example .env.local   # fill in Firebase values
npm install && npm run dev
```

## Limits

Rectangular fields only; no GNSS/RTK, ISOBUS or steering controller
connection. Not for controlling a vehicle.
