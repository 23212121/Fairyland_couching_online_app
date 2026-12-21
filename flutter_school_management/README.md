# Fairyland School Management UI

Standalone Flutter app for **school** administrators, teachers, and school students. It does not include online coaching menus, catalog, or LMS.

## Prerequisites

- Flutter SDK (same as repo `flutter_app`)
- API gateway running (default `http://localhost:9080`)

## Run (web)

```bash
cd flutter_school_management
flutter pub get
flutter run -d web-server --release --web-port 7359
```

Open `http://localhost:7359` and sign in at `/login`.

## Demo sign-in

Use school accounts (e.g. school teacher/admin). Coaching-only accounts are rejected at login.

Default API base is set in `lib/session.dart` (`http://localhost:9080` on web).