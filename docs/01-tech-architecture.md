# 01 — Tech Architecture & NFR

## Ringkasan Sistem

OvaPOS terdiri dari dua komponen dalam satu mono-repo:

1. **Mobile POS** (`apps/mobile/`) — Flutter tablet app, **100% offline** untuk
   operasional inti.
2. **Backend API** (`services/api/`) — PHP + Laravel, **berjalan di cPanel
   shared hosting**, opsional untuk fitur yang butuh server.

Mobile tetap bisa dipakai penuh walau backend mati/tidak ada. Backend dipakai
untuk QRIS dinamis, backup cloud self-hosted, webhook order online (GoFood /
GrabFood / ShopeeFood), dan admin web dashboard.

## Tech Stack

### Mobile (`apps/mobile/`)

| Komponen | Pilihan | Versi |
|----------|---------|-------|
| Framework | Flutter | 3.24.x (Dart 3.5.x) |
| State | Riverpod | 2.x |
| DB lokal | Drift + SQLCipher | 2.x |
| Barcode scanner | `mobile_scanner` | latest |
| Printer ESC/POS | `esc_pos_utils_plus` | latest |
| Bluetooth | `flutter_blue_plus` | latest |
| PDF | `pdf` | latest |
| Excel | `excel` | latest |
| File picker | `file_picker` | latest |
| Share | `share_plus` | latest |
| HTTP client | `dio` | latest |

Target: Android 8.0 (min SDK 26) → Android 14 (target SDK 34). Orientasi
landscape default, portrait didukung. Layar 7"–10", optimal 1280×800.

> **Catatan MVP (Sesi 6.5):** SQLCipher ditunda ke M2. MVP memakai SQLite
> unencrypted; PIN kasir/manager di-hash bcrypt (tidak plaintext). Backup
> adalah salinan file DB unencrypted dan tidak boleh dibagikan ke pihak
> tidak terpercaya.

### Backend (`services/api/`)

| Komponen | Pilihan | Versi |
|----------|---------|-------|
| Bahasa | PHP | 8.3 |
| Framework | Laravel | 13.x |
| Database | MySQL 8 / MariaDB 10.6+ | native cPanel |
| Auth | Laravel Sanctum (token) | — |
| Validasi | FormRequest + Rule | — |
| OpenAPI | Scramble (auto-generate) | latest |
| Test | Pest | latest |
| Linter | Laravel Pint | latest |
| Static analysis | Larastan (PHPStan) | latest |
| Deploy | cPanel (shared hosting) | — |

**Swagger UI** tersedia di `/docs/api` (Scramble). OpenAPI JSON di
`/docs/api.json`. Scramble auto-generate dari FormRequest + Controller
return type + Model — **tidak perlu annotation manual**. Setiap endpoint
baru langsung terdokumentasi.

Alternatif jika Scramble bermasalah di hosting Anda: `darkaonline/l5-swagger`
(annotation-based). Default: **Scramble**.

## Arsitektur Offline-First (Mobile)

- Semua fitur inti **berjalan tanpa internet**: penjualan, produk, stok,
  transaksi, laporan, struk, shift.
- Sinkronisasi cloud bersifat **opsional dan manual** (tombol "Backup ke
  Cloud" atau "Backup ke Google Drive").
- Versi awal: **single-device per toko** (tanpa sync real-time antar tablet).
- Repository pattern: UI → Provider → UseCase → Repository → Drift (SQLite).
- Drift sebagai source of truth lokal.

## Arsitektur Backend

- REST API stateless + Bearer token (Sanctum).
- Semua endpoint prefix `/api/v1/`.
- Scramble auto-generate OpenAPI 3.1 dari kode.
- Error format konsisten:
  `{ "error": { "code": "ERR_CODE", "message": "...", "details": {} } }`.
- Semua route wajib punya FormRequest (validasi) + Controller return typed.
- Log ke `storage/logs/laravel.log`, dirotasi harian.

## Non-Functional Requirements

### Mobile
- Cold start < 3 detik.
- Buka katalog produk < 300 ms.
- Checkout < 1 detik.
- Cetak struk < 2 detik.
- APK size < 40 MB.
- RAM < 300 MB saat aktif.
- DB pakai WAL mode.
- Tombol minimum 48dp.

### Backend (di cPanel)
- p95 latency < 500 ms (shared hosting, realistis).
- Memory per request < 64 MB (default PHP-FPM).
- Semua endpoint wajib ter-dokumentasi di Scramble.
- Tidak boleh butuh ekstensi PHP di luar default cPanel:
  `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `xml`, `ctype`, `json`,
  `bcmath`, `fileinfo`. (Semua default ada di cPanel.)
- Tidak boleh butuh root / background daemon (shared hosting tidak izinkan).
- Cron untuk scheduler: 1 baris di cPanel Cron Jobs.
- Tidak boleh butuh Redis / queue worker permanent. Queue pakai `sync` driver
  (atau `database` jika perlu, jalan lewat cron `queue:work --once`).

## Struktur Folder Mobile
