# Fairyland Online Coaching UI

Standalone Flutter app for **online coaching**: content studio, catalog, LMS, batches, tests, and coaching students. It does not include the school management console (`/school/manage/*`).

## Prerequisites

- Flutter SDK (same as repo `flutter_app`)
- API gateway running (default `http://localhost:9080`)

## Run (web)

```bash
cd flutter_coaching_management
flutter pub get
flutter run -d web-server --release --web-port 7360
```

Open `http://localhost:7360` and sign in at `/login`.

## Demo sign-in

Use coaching/admin/teacher or coaching student accounts. School-only accounts are rejected at login.

Default API base is set in `lib/session.dart` (`http://localhost:9080` on web).