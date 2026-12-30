# Runtime Validation Report

**Generated:** 2026-12-30
**Target:** `C:\Users\Firas\Desktop\MAP-project`
**Application type:** Flutter native mobile application (SQLite); no browser E2E tier applies.

## Summary

| Step | Status | Exit code | Details |
|---|---|---:|---|
| Emulator startup | PASS | 0 | `flutter run -d emulator-5554 -t lib\main.dart`; APK built, installed, and app reached Flutter runtime. |
| Integration and unit tests | PASS | 0 | `flutter test`; 151 tests passed, including three app-flow integration suites and the narrow-screen attendance-history regression. |
| Attendance-history widget tests | PASS | 0 | `flutter test test\screens\attendance_history_screen_test.dart`; 2 tests passed. |
| Static analysis | INFO findings | 1 | `flutter analyze`; 15 info-level diagnostics, no warnings or errors. |
| Demo seeding on emulator | UNVERIFIED | 0 | The command lost its device connection before printing a seeder result. Automated seeder tests passed as part of the full suite. |

## Validation evidence and gaps

- Device detected: Android emulator `emulator-5554` (Android 17 / API 37).
- The application built and launched on the emulator. No manual form entry using a physical or emulated Arabic keyboard was performed.
- The test suite uses isolated SQLite test databases; Docker and browser tooling are not required for this native app.
- Browser E2E was not applicable. The narrow-screen widget test uses a 320 × 640 logical viewport and asserts no Flutter layout exception when attendance filters are expanded.
- `flutter analyze` exits non-zero because 15 info-level findings remain. They are not build errors or warnings and were not part of this focused change.

## Overall

**NEEDS SIGN-OFF** — automated tests pass and the app launches, but Arabic keyboard entry was not manually exercised and emulator seeding was not confirmed.
