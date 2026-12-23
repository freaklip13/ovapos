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

## Build Release APK

### Prasyarat
- Flutter 3.24.5+
- Android SDK + build tools
- Keystore release (JANGAN commit)

### Setup Keystore (sekali, oleh owner)
```bash
keytool -genkey -v -keystore ~/ovapos-release.jks -keyalg RSA \
  -keysize 2048 -validity 10000 -alias ovapos
```
Buat `android/key.properties` (sudah di .gitignore):
```
storePassword=...
keyPassword=...
keyAlias=ovapos
storeFile=/absolute/path/ovapos-release.jks
```
Password disimpan di password manager, bukan di repo.

### Build
```bash
flutter pub get
flutter build apk --release
```
Output: `build/app/outputs/flutter-apk/app-release.apk`

### Verify
```bash
ls -lh build/app/outputs/flutter-apk/app-release.apk
apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk
```

