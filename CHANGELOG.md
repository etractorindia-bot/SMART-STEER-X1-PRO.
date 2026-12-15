# Changelog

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
