# OvaPOS Mobile

Aplikasi kasir tablet Flutter untuk OvaPOS (offline-first).

## Stack

Flutter 3.24.x · Riverpod · Drift + SQLCipher · `esc_pos_utils_plus` ·
`mobile_scanner` · `flutter_blue_plus` · `dio` · `pdf`/`excel`/`share_plus` ·
`go_router`.

## Menjalankan

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run
```

## Struktur

```
lib/
  app/        # router, theme
  core/       # db (Drift), di (Riverpod), utils, errors, constants
  features/   # auth, products, inventory, sales, transactions, printing,
              # reports, settings, shift, backup, customers, staff, suppliers
  shared/     # widgets, models
```

Skema database v1 ada di `docs/02a-drift-schema-v1.sql`; Sesi 0 baru
mengimplementasikan tabel `settings`.
