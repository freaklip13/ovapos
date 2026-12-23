# OvaPOS Mobile (draft)

Aplikasi kasir tablet Flutter untuk OvaPOS. **Belum dibuat** — skeleton
menunggu Flutter SDK 3.24.x terpasang (Sesi 0).

Setelah SDK tersedia:

```bash
flutter create --org id.ovapos --project-name ovapos .
flutter pub get
flutter analyze
flutter test
```

Struktur folder mengikuti `docs/01-tech-architecture.md`:

```
lib/
  app/        # router, theme, app widget
  core/       # db (Drift), di (Riverpod), utils, errors, constants
  features/   # auth, products, sales, transactions, printing, ...
  shared/     # widgets, models
```
