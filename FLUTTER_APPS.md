# Flutter UI apps

| Folder | Deploy as | Web port (suggested) | Login |
|--------|-----------|----------------------|--------|
| `flutter_school_management/` | School product | **7359** | `/login` |
| `flutter_coaching_management/` | Coaching product | **7360** | `/login` |
| `flutter_app/` | Combined school + coaching (optional) | 7358 | `/portal` or `/login` |

Each app has its own `lib/`, `pubspec.yaml`, and build output. They share the same backend API; there is **no Dart package dependency** between the two UIs (duplicated `api.dart` / `session.dart` per app by design).

Build both for production:

```bash
cd flutter_school_management && flutter build web
cd ../flutter_coaching_management && flutter build web
```

Deploy each `build/web` folder to separate hosts or paths (e.g. `school.example.com` vs `coaching.example.com`).