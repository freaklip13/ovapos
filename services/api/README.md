# OvaPOS API

Backend Laravel untuk OvaPOS. Berjalan di cPanel shared hosting (tanpa Docker,
tanpa VPS). Aplikasi mobile tetap berfungsi penuh secara offline; backend
opsional untuk QRIS dinamis, backup cloud, webhook marketplace, dan admin web.

## Stack

| Komponen | Versi |
|---|---|
| PHP | 8.3 |
| Laravel | 13.x |
| Database | MySQL 8 / MariaDB 10.6 (produksi), SQLite (lokal/test) |
| Auth | Laravel Sanctum |
| OpenAPI | Scramble |
| Test | Pest / PHPUnit |
| Linter | Laravel Pint |
| Static analysis | Larastan (PHPStan level 8) |

## Setup Lokal

```bash
cd services/api
composer install
cp .env.example .env          # Windows: Copy-Item .env.example .env
php artisan key:generate
# isi DB_* di .env (MySQL), atau pakai sqlite untuk cepat:
#   DB_CONNECTION=sqlite
#   DB_DATABASE=/absolute/path/database/database.sqlite
php artisan migrate
php artisan serve
```

Backend berjalan di `http://127.0.0.1:8000`.

## Test & Quality

```bash
php artisan test
vendor/bin/pint --test
vendor/bin/phpstan analyse
composer audit
```

Test memakai SQLite in-memory (lihat `phpunit.xml`), tidak menyentuh DB lokal.

## Endpoint

| Method | Path | Keterangan |
|---|---|---|
| GET | /api/v1/health | `{"status":"ok","time":"<ISO UTC>"}` |
| GET | /docs/api | Scramble UI |
| GET | /docs/api.json | OpenAPI JSON |

## Catatan Keamanan

- JANGAN commit `.env`, `*.db`, `vendor/`, `storage/logs/`.
- `.env` produksi: `APP_ENV=production`, `APP_DEBUG=false`, `APP_URL` HTTPS.
- Deploy cPanel mengikuti `docs/15-cpanel-deployment.md`.
- Pin dependency lewat `composer.json`/`composer.lock`; jalankan
  `composer audit` sebelum rilis.
