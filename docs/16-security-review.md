# 16 — Security Review (MVP)

## Tujuan

Mencatat hasil review keamanan MVP OvaPOS: checklist, temuan, perbaikan
yang sudah dilakukan, dan hal yang sengaja ditunda. Dokumen ini jujur
mencatat risiko yang masih ada.

## Ruang Lingkup

- Dibahas: autentikasi, perlindungan data, validasi input, permission,
  jaringan backend, penyimpanan, logging.
- Tidak dibahas: hardening OS/device, audit backend produksi, penetration
  test pihak ketiga.

## Checklist

### Authentication
- [x] PIN di-hash bcrypt (bukan plaintext).
- [x] PIN salah 5× → lockout sementara (1 menit).
- [x] Session timeout idle 15 menit + auto-logout (`IdleWatcher`).
- [~] Auto-logout saat app di-background melewati timeout (timer bergantung
  pada perilaku OS; diverifikasi di device pada Sesi 7).
- [x] Aksi sensitif (void, refund, restore, cash-out) meminta approval
  PIN manager/owner.
- [x] Restore backup hanya owner (`backup.restore`).

### Data Protection
- [x] PIN hash tidak pernah di-log (hasil grep bersih).
- [x] Export staff XLSX tidak menyertakan `pin_hash` (dites).
- [ ] SQLCipher: **ditunda ke M2** (lihat Deferral).
- [x] Backup hanya dibagikan lewat aksi eksplisit user (`share_plus`),
  tidak pernah upload otomatis.
- [x] Database berada di direktori dokumen aplikasi (tidak world-readable
  tanpa akses perangkat).

### Input Validation
- [x] Form memvalidasi tipe, panjang, dan rentang (produk, shift, diskon).
- [x] Akses DB lewat Drift berparameter (SQL injection aman).
- [x] File restore divalidasi sebagai SQLite + schema + checksum sebelum
  menyentuh DB aktif.

### Permission Enforcement
- [x] Permission dicek di service layer (checkout, void, refund, restore,
  shift).
- [x] Router guard menolak deep link tanpa permission.
- [x] Tombol UI disembunyikan/dinonaktifkan sesuai permission.

### Network (Backend API)
- [x] Tidak ada API URL/credential hardcoded di aplikasi mobile.
- [ ] Token backend di secure storage: **belum ada** karena integrasi
  mobile → backend belum diimplementasikan (M2/M3).
- [x] HTTPS diwajibkan di deployment backend (`docs/15`).
- [~] Sanctum token, rate limit, CORS: spesifikasi ada di docs; implementasi
  backend penuh menyusul M2.

### Storage
- [x] DB di app documents dir.
- [x] Tidak ada data sensitif di shared preferences (belum dipakai).
- [~] Session keys (`session.user_id`, `session.last_activity`) di tabel
  settings sebagai teks biasa — bukan password, dapat diterima; dicatat
  untuk review M2.

### Logging
- [x] Tidak ada log PIN/token/password.
- [x] Pesan error UI tidak menampilkan stack trace internal.

## Findings

| # | Temuan | Severity | Status |
|---|---|---|---|
| 1 | SQLCipher belum diterapkan | Tinggi (data at rest) | Defer M2 |
| 2 | Lockout PIN 1 menit tetap, belum bertingkat 1/5/15 menit | Sedang | Partial; defer M2 |
| 3 | PIN hanya 6 digit, tanpa aturan kompleksitas | Sedang | Defer M2 |
| 4 | Backup file unencrypted (salinan DB) | Tinggi | Defer M2 (SQLCipher) |
| 5 | Tidak ada certificate pinning untuk API | Rendah | Defer M2 |
| 6 | Token backend belum disimpan di secure storage | Rendah | N/A sampai integrasi backend |
| 7 | Rate limit backend baru spesifikasi | Sedang | M2 |
| 8 | Tidak ada proteksi screenshot / root detection | Rendah | M2/TBD |

## Deferral to M2

- SQLCipher encryption + backup encryption dengan key management dan
  jalur recovery.
- PIN complexity rules dan lockout bertingkat.
- Certificate pinning, rate limiting backend, dan penyimpanan token di
  secure storage.
- Session key storage review.

## Referensi

- `03-auth-permissions-audit.md`
- `12-backup-restore.md`
- `13-edge-cases.md`
- `15-cpanel-deployment.md`
