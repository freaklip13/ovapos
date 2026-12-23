# 15 — Deployment Backend ke cPanel

## Tujuan

Menetapkan cara men-deploy backend Laravel 11 OvaPOS ke cPanel shared
hosting (tanpa Docker, tanpa VPS), termasuk struktur direktori, konfigurasi
`.env`, database, cron, permission, rilis, rollback, dan troubleshooting.

## Ruang Lingkup

- Dibahas: deploy awal, update rilis, konfigurasi cPanel, keamanan, health check.
- Tidak dibahas: setup aplikasi Flutter, desain API, CI/CD penuh (TBD),
  konfigurasi DNS detail provider domain.
- Hosting referensi: PHP 8.3, MySQL 8/MariaDB 10.6, cPanel dengan File
  Manager, MySQL wizard, Cron Jobs, MultiPHP Manager, dan AutoSSL.

## Spesifikasi

### Arsitektur Deployment

```
Internet ──> api.ovapos.id (subdomain, HTTPS/AutoSSL)
                    │ document root
                    ▼
        /home/<user>/ovapos-api/public   ← hanya public/
                    │
        /home/<user>/ovapos-api/        ← app, .env, storage (di luar docroot)
```

- Backend berjalan sebagai aplikasi Laravel biasa di shared hosting.
- JANGAN menaruh `.env`, `storage/`, `vendor/` di dalam document root.
- Tidak ada daemon permanen: queue default `sync`, scheduler lewat cron.
- Satu instalasi = satu environment (`production`).

### Prasyarat

| Komponen | Syarat | Dicek di |
|---|---|---|
| PHP | 8.3 (MultiPHP Manager) | cPanel → MultiPHP |
| Ekstensi PHP | bcmath, ctype, curl, dom, fileinfo, gd, json, mbstring, openssl, pdo_mysql, tokenizer, xml, zip | Select PHP Version → Extensions |
| MySQL | 8.0 / MariaDB 10.6, utf8mb4 | cPanel → MySQL Databases |
| Composer | 2.x (SSH/Terminal) | `composer -V` |
| SSH/Terminal | Opsional tetapi disarankan | cPanel → Terminal |
| Cron Jobs | Aktif | cPanel → Cron Jobs |
| SSL | AutoSSL / Let's Encrypt | cPanel → SSL/TLS Status |
| Resource | PHP memory ≥ 256 MB, disk sesuai kuota | MultiPHP INI Editor |

### Struktur Direktori

```
/home/<user>/
├── ovapos-api/              # root aplikasi Laravel
│   ├── app/ bootstrap/ config/ database/ routes/
│   ├── storage/
│   ├── vendor/
│   ├── .env                 # permission 600
│   └── public/              # SATU-SATUNYA docroot subdomain
└── releases/                # arsip rilis sebelumnya (rollback)
```

Buat subdomain `api.ovapos.id` lalu ubah Document Root ke
`/home/<user>/ovapos-api/public`. Bila panel tidak mengizinkan docroot di luar
`public_html`, eskalasi ke support hosting; JANGAN menaruh seluruh app di
`public_html`.

### Deploy Awal

1. Buat subdomain + docroot, aktifkan AutoSSL, paksa HTTPS.
2. Buat database dan user MySQL (privilege hanya untuk DB itu).
3. Siapkan kode:
   - Via cPanel Git Version Control: clone repo, checkout tag rilis.
   - Atau SSH: `git clone <repo> ovapos-api && cd ovapos-api`.
4. Install dependency:
   ```bash
   composer install --no-dev --optimize-autoloader
   cp .env.example .env
   php artisan key:generate
   ```
5. Isi `.env` (bagian berikut), lalu:
   ```bash
   php artisan migrate --force
   php artisan db:seed --force
   php artisan storage:link
   php artisan config:cache
   php artisan route:cache
   php artisan view:cache
   ```
6. Set permission: `storage/` dan `bootstrap/cache/` 775, file 644. JANGAN 777.
7. Verifikasi: `curl -I https://api.ovapos.id/api/v1/health`.

### Konfigurasi .env

| Key | Contoh | Catatan |
|---|---|---|
| APP_NAME | OvaPOS API | — |
| APP_ENV | production | Wajib |
| APP_KEY | base64:… | Hasil `key:generate`; simpan rahasia |
| APP_DEBUG | false | Wajib false |
| APP_URL | https://api.ovapos.id | Wajib HTTPS |
| LOG_CHANNEL | daily | Log di `storage/logs` |
| LOG_LEVEL | warning | Kurangi noise produksi |
| DB_CONNECTION | mysql | — |
| DB_HOST | localhost | Umumnya localhost di cPanel |
| DB_DATABASE | `<user>_ovapos` | Prefix user cPanel |
| DB_USERNAME | `<user>_ovapos` | Buat di MySQL wizard |
| DB_PASSWORD | … | Simpan di password manager |
| CACHE_STORE | file | Tanpa Redis di shared hosting |
| SESSION_DRIVER | database | Atau file |
| QUEUE_CONNECTION | sync | Tidak ada worker permanen |
| FILESYSTEM_DISK | local | Backup/export |
| SANCTUM_STATEFUL_DOMAINS | admin.ovapos.id | Hanya bila SPA admin |
| APP_TIMEZONE | UTC | Waktu disimpan UTC |

File `.env` permission `600` dan tidak pernah masuk repository.

### Database

- Charset `utf8mb4`, collation `utf8mb4_unicode_ci`.
- User DB hanya memiliki privilege pada database OvaPOS.
- Seeder produksi harus idempotent (role default, owner awal, setting default).
- JANGAN pernah menjalankan `migrate:fresh` atau `db:wipe` di produksi.
- Backup sebelum migrasi:
  ```bash
  mysqldump -u <user> -p <db> > ~/releases/db-$(date +%Y%m%d-%H%M).sql
  ```
- Migrasi produksi harus backward-compatible satu versi (expand → migrate →
  contract) agar rollback aplikasi lama tetap jalan.

### Queue & Scheduler

Queue default `sync`; bila dibutuhkan antrean, gunakan cron terbatas:

```bash
# Scheduler, setiap menit
* * * * * /usr/local/bin/php /home/<user>/ovapos-api/artisan schedule:run >> /dev/null 2>&1

# Queue tanpa daemon (opsional), setiap 5 menit
*/5 * * * * /usr/local/bin/php /home/<user>/ovapos-api/artisan queue:work --stop-when-empty --tries=3 >> /dev/null 2>&1
```

Gunakan path PHP CLI hosting (`which php`), bukan path default sistem. Cek
`php artisan schedule:list` setelah deploy.

### Storage & Permission

- Direktori writable: `storage/app`, `storage/framework/cache`, `storage/framework/sessions`, `storage/framework/views`, `storage/logs`, `bootstrap/cache`.
- `storage:link` membuat `public/storage`. Bila symlink diblokir, simpan file publik langsung di `public/uploads` dan akses lewat route terkontrol.
- Batas upload untuk file backup: `upload_max_filesize = 20M`,
  `post_max_size = 25M`, `max_execution_time = 120` (sesuai 12).
- Hapus file sementara backup/export lama agar kuota tidak penuh.

### Optimasi

```bash
composer install --no-dev --optimize-autoloader --classmap-authoritative
php artisan config:cache
php artisan route:cache
php artisan view:cache
php artisan event:cache
```

Setelah mengubah `.env` atau config: `php artisan optimize:clear` lalu cache
ulang. Pastikan OPcache aktif di MultiPHP.

### Scramble (OpenAPI)

- Generate saat rilis: `php artisan scramble:export --path=public/docs/openapi.json`.
- Di produksi batasi akses dokumentasi (basic auth middleware atau hanya
  file statis tanpa UI interaktif).
- Dokumentasi harus mencerminkan endpoint `/api/v1` yang aktif, termasuk
  stub backup (`501`) dan health check.
- Jangan pernah menaruh token/credential di contoh request.

### Health Check & Monitoring

`GET /api/v1/health` → `200`:

```json
{ "status": "ok", "database": true, "version": "1.0.0", "time": "2026-12-23T03:15:00Z" }
```

Bila DB gagal: `503` dengan `{"status":"degraded","database":false}`.
Pantau kuota disk, ukuran log, cron terakhir jalan, dan status AutoSSL.

### SSL, HTTPS, CORS

- AutoSSL wajib aktif; redirect HTTP → HTTPS.
- CORS hanya untuk domain web admin (mobile tidak memerlukan CORS).
- Sanctum stateful hanya untuk domain admin; token perangkat untuk mobile.
- `APP_URL` harus HTTPS agar URL di response tidak mixed content.

### Update Rilis & Rollback

1. Backup DB + arsipkan kode lama ke `releases/<tanggal>/`.
2. Aktifkan maintenance singkat bila perlu: `php artisan down --retry=30`.
3. Upload/checkout kode baru, `composer install`, `migrate --force`,
   `optimize:clear`, cache ulang.
4. `php artisan up`, lalu smoke test (health, login, 1 endpoint baca).
5. Rollback: kembalikan folder rilis lama (dan DB backup bila migrasi tidak
   reversible), `optimize:clear`, ulangi smoke test.

Jangan menyimpan backup di docroot publik.

### Troubleshooting

| Gejala | Penyebab umum | Tindakan |
|---|---|---|
| 500 tanpa detail | Error Laravel | Cek `storage/logs/laravel.log`; JANGAN set `APP_DEBUG=true` di produksi terbuka |
| 403 halaman | Permission salah/pemilik file | Set 775 untuk storage, 644 file; cek owner |
| 404 semua route | Docroot salah / `.htaccess` hilang | Arahkan docroot ke `public/`, pastikan `.htaccess` ada |
| 419 CSRF | Session/cookie salah untuk SPA | Cek `SANCTUM_STATEFUL_DOMAINS`, `SESSION_DOMAIN`, HTTPS |
| Mixed content | `APP_URL` http | Ganti ke HTTPS, cache ulang config |
| Composer out of memory | Batas memori | `COMPOSER_MEMORY_LIMIT=-1 composer install` |
| 503 health DB | Kredensial/DB down | Cek `.env`, user privilege, `localhost` |
| Cron tidak jalan | Path PHP salah / cron mati | Pakai path PHP CLI yang benar, cek log cron |
| Upload backup gagal | Batas PHP/kuota | Naikkan `upload_max_filesize`, bersihkan file lama |
| AutoSSL gagal | DNS belum propagasi | Cek DNS subdomain, retry di cPanel |

## Aturan Bisnis

1. Deploy hanya ke cPanel shared hosting; JANGAN menambah Docker atau VPS.
2. `.env` dan `storage/` tidak boleh berada di document root.
3. `APP_DEBUG=false` dan `APP_ENV=production` di semua environment produksi.
4. Backup database sebelum setiap migrasi; tidak ada `migrate:fresh` di produksi.
5. Queue default `sync`; scheduler berjalan lewat cron setiap menit.
6. Permission file tidak boleh 777.
7. Rilis dilakukan dari kode yang ter-commit (tag/commit), bukan drag-and-drop.
8. Migrasi harus backward-compatible agar rollback mungkin.
9. Setiap rilis diakhiri smoke test health check + login.
10. Rahasia (DB password, APP_KEY, token) tidak masuk repo maupun log.

## Contoh Kasus

**Kasus 1 — Deploy pertama.**
Input: server cPanel kosong, repo sudah di GitHub.
Output: subdomain `api.ovapos.id` → docroot `ovapos-api/public`; DB
`user_ovapos` dibuat; `composer install --no-dev`; `.env` diisi; migrate +
seed; storage link; cron scheduler; `GET /api/v1/health` mengembalikan 200
`{"status":"ok","database":true}`.

**Kasus 2 — Update rilis dengan migrasi.**
Input: tag `v1.1.0` menambah kolom/index.
Output: backup DB, arsip kode lama, maintenance 30 detik, checkout tag,
composer install, `migrate --force`, cache ulang, `up`, smoke test. Bila
health check gagal: kembalikan kode lama dan DB backup, lalu selidiki log.

## Acceptance Criteria

- [ ] Subdomain HTTPS aktif dengan docroot hanya ke `public/`.
- [ ] `.env` di luar docroot dan permission 600.
- [ ] `APP_DEBUG=false`, `APP_ENV=production`.
- [ ] Migrasi + seeder idempotent berjalan tanpa `migrate:fresh`.
- [ ] Storage dan bootstrap cache writable tanpa 777.
- [ ] Cron `schedule:run` terpasang dan terbukti jalan.
- [ ] Health check 200 saat DB normal dan 503 saat DB gagal.
- [ ] Scramble menghasilkan OpenAPI yang dapat diakses terbatas.
- [ ] Update rilis dan rollback didokumentasikan dan diuji sekali.
- [ ] Backup DB dibuat sebelum migrasi.
- [ ] Tidak ada rahasia di repo, docroot publik, atau log.

## Referensi

- 00-README.md, 01-tech-architecture.md, 02-database.md
- 03-auth-permissions-audit.md, 09-reports-dashboard.md
- 12-backup-restore.md, 14-milestones.md
- TBD — CI/CD otomatis penuh dan Docker: di luar ruang lingkup MVP.
