# نظام إدارة المحاضرات والحضور

Flutter application for managing students, instructors, subjects, sections,
enrollments, lectures, attendance, reports, and dashboard data.

## Run the application

```powershell
flutter pub get
flutter run
```

## Local demo data

The seeder adds linked sample accounts and academic data to the app's local
SQLite database. It is repeatable, preserves existing records, and does not
change the database schema. Run it on the Android emulator before launching the
app:

```powershell
flutter run -d emulator-5554 -t tool\seed_demo_data.dart
flutter run -d emulator-5554
```

New demo accounts use `DemoPass2026`. Re-running the seeder does not reset
passwords on accounts that already exist.

- Admin: `demo_admin`
- Registrar: `demo_registrar`
- Supervisor: `demo_supervisor`
- Instructors: `demo_instructor01` through `demo_instructor10`

These are local QA credentials; do not use them in a production database. To
remove only untouched rows carrying the seeder's demo markers, run:

```powershell
flutter run -d emulator-5554 -t tool\seed_demo_data.dart --dart-define=RESET_DEMO=true
```

Reset aborts if demo records have been connected to non-demo records or their
demo markers were changed. It never resets or deletes the entire database.
