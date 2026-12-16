# ROBOTRAC RT SMART STEER X1 PRO
## V8.4.0+14 | Development candidate | 16 December 2026

**Status: source package for internal review. No newly compiled APK, deployed dashboard, RTK integration, live steering, vehicle safety approval or commercial release is claimed.** This simulator must never be used to control a vehicle.

### 1. Package and changes
- Flutter app: field planning, pass/turn timing, draft-field protection, compact layout, simulated job reporting.
- React dashboard: simulation labels, mode-aware exports, CSV text escaping and formula neutralization.
- Firebase rules and setup are inherited; new simulation metadata is additive. Test access control and migration against a separate staging project before any cloud use.
- Android, web, screenshots and demo CI: output downloadable artifacts instead of force-pushing generated content. Firebase deployment requires a manually dispatched workflow with credentials.
- Original prototype firmware and CAD are retained unchanged for engineering review. They are not validated hardware designs or drive-by-wire integration.
- Based on GitHub main snapshot 5ea18bd04de6a2db22caa0dd644293ffd4618b9e. The public repository was not modified.

### 2. Verify and build
1. Extract this ZIP. Review the source diff with the existing repository.
2. Commit approved changes to an internal private review repository. Include hidden .github files. Keep credentials out of source and confirm workflow permissions.
3. Run Actions → Android APK. Review analyzer and test results; download the development artifact only if all checks pass.
4. On an isolated test Android phone/tablet, verify app version, portrait/landscape, field validation, generate/start/pause/resume/reset, speed, timing, report and offline behavior. Never connect a steering actuator.
5. Run Web & Firebase without production secrets first. Verify clean build, CSV tests, simulated labels, auth/rules with a dedicated test project. After manual approval, use staging credentials for a staging-only deployment.
6. Keep the inherited known development signing key restricted to testing. Use a newly generated confidential production signing key for any later release; the inherited key is not secure for distribution. A change of certificate can prevent an in-place upgrade.

### 3. Proposed 10-day sprint (17–26 December 2026; ownership for founder confirmation)

| Day | Work package | Proposed owner / evidence |
|---|---|---|
| 1 | Baseline source review and CI setup | Sujeet Pandit / private commit and workflow log |
| 2 | Android build and install testing | Atharva Chavan, Sujeet / build log and device screenshots |
| 3 | Responsive UI and language QA | Sakshi Wagh / layout test checklist |
| 4 | Planner and simulation edge-case tests | Atharva / test cases and results |
| 5 | Firebase staging data and permissions | Ruturaj Withate / rule tests and access matrix |
| 6 | Dashboard, report and CSV verification | Ruturaj, Sakshi / sample export and review |
| 7 | Engineering review of RTK, CAN and steering interfaces | Avishkar Chondhe / interface specification and hazards register; no actuation |
| 8 | Isolated bench inventory and fault-safety plan | Avishkar, Atharva / reviewed bench plan, no vehicle motion |
| 9 | Regression and internal demo | Sanjana Patni / test report and open-defect list |
| 10 | Go/no-go on simulator candidate | Ashok Argade with engineering team / signed review decision |

A 10-day simulator sprint is not a promise of an autonomous tractor product. Hardware integration, verified fail-safe design, independent safety review, controlled testing and applicable approvals are separate workstreams.

### 4. Acceptance checklist
- [ ] Flutter analyzer and all unit tests pass on CI.
- [ ] Android APK installs and displays V8.4.0.
- [ ] No stale or invalid field settings can start a mission.
- [ ] Pause/reset, completed mission and lifecycle behavior verified.
- [ ] Small screens show the map and controls without overflow.
- [ ] Simulated telemetry/reports cannot be mistaken for measured field data.
- [ ] Staging permissions, account role separation and licence behavior validated.
- [ ] No private keys or production credentials distributed.
- [ ] All open defects recorded; founder signs internal simulator release.
- [ ] Steering output remains disabled.

### 5. Verification in this workspace
- Node CSV unit tests: three tests passed (escaping, spreadsheet formula-like input, ordinary numbers/null).
- YAML/JSON parsing and ZIP integrity: included in package validation.
- Flutter analysis, Flutter unit/widget tests, Android APK, full web bundle and cloud rules/runtime: not executed locally; SDK/dependencies not available. CI and device tests are mandatory before acceptance.
- No connected machinery tested. No changes made to firmware or CAD.
