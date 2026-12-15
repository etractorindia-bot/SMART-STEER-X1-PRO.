# Implementation status (V7.0 work in progress)

## Implemented and executed (25 pytest tests passing locally)
- AUTOPATH engine (`path-engine/autopath`): lat/lon↔local metres, polygon validation (self-intersection, zero area, NaN), area in acres/hectares, AB/A+ zigzag passes, 0.6–6 m width validation, overlap, headland, obstacle exclusion, turn-feasibility flag, distance/time estimate, GeoJSON/JSON export (offline).
- Tractor movement simulator with state machine; telemetry labelled SIMULATED / STALE / UNAVAILABLE.
- NMEA GGA parser with checksum, GNSS signal-loss monitor.
- Safety model: actuation permanently locked (`SafetyController.can_actuate()` is always False).
- CI: `path-engine.yml` (tests), `android-apk.yml` (Flutter debug APK; skipped until `mobile/pubspec.yaml` exists).

## Not implemented (no evidence of any build/test for these)
Flutter app and APK, Laravel backend/migrations/Sanctum, SQLite sync, UBX/RTCM/NTRIP, hardware interfaces, STM32 firmware, ROS2/Gazebo, curved/spiral/orchard planning, demo video, deployment docs, ISO 25119/18497/12100 review.
The Android workflow has never been executed; no APK exists.
Path output is never "real_world_suitable" until measured tractor geometry, HIL testing and field validation are done.
