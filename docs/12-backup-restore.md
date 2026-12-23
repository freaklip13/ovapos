# 12 — Backup, Restore & Export Data

## Tujuan

Mendefinisikan cara OvaPOS membuat backup (otomatis lokal, manual, Google
Drive, backend), memvalidasi dan memulihkan data dengan aman, mengekspor data
untuk audit/migrasi, serta aturan keamanan dan audit yang mengikat.

## Ruang Lingkup

> **Catatan MVP (Sesi 6.5):** SQLCipher ditunda ke M2. Pada MVP, backup adalah
> salinan SQLite unencrypted; aturan enkripsi/password di dokumen ini berlaku
> setelah enkripsi DB diimplementasikan di M2. PIN pengguna tetap di-hash
> bcrypt.

- Dibahas: backup lokal otomatis/manual, format file & manifest, Drive,
  endpoint backend, restore, export XLSX, keamanan, audit, edge case.
- Tidak dibahas: enkripsi detail SQLCipher (02/01), auth (03), deploy backend
  (15), laporan (09).

## Spesifikasi

### Prinsip Backup

1. Backup adalah salinan konsisten database, bukan file yang disalin saat
   transaksi berjalan. Gunakan SQLite online backup API setelah WAL
   checkpoint.
2. Tulis ke file sementara, verifikasi checksum, lalu rename atomik. File
   parsial dihapus bila gagal.
3. Backup tidak pernah mengubah data sumber.
4. Setiap backup dan restore tercatat di audit log.

### Backup Lokal Otomatis

- **Trigger utama**: saat pertama kali aplikasi dibuka pada hari baru
  (setelah DB berhasil dibuka, tidak ada transaksi berjalan). Dipilih karena
  idle dan "tutup app" tidak dapat diandalkan (proses bisa dibunuh OS).
- **Trigger sekunder**: idle 10 menit bila hari itu belum ada backup.
- Satu backup otomatis per hari; kegagalan dicoba ulang saat idle berikutnya.
- **Retensi**: 7 file otomatis terbaru. File manual tidak dihapus otomatis.
  Jangan pernah menghapus backup terakhir meskipun retensi tercapai.
- **Lokasi**: direktori support aplikasi `backups/` (tidak dapat diakses
  pengguna lain tanpa root/akses perangkat).
- **Nama file**: `ovapos-auto-YYYYMMDD-HHMMSS.db.enc` + manifest
  `...db.enc.json`.
- Prefix `auto` dan `backup` membedakan sumber backup untuk audit dan cleanup
  retensi (retensi 7 file hanya untuk auto; manual tidak dihapus otomatis).
- **Format**: file SQLite (unencrypted di MVP; SQLCipher dengan kunci dari
  secure storage perangkat di M2) + manifest JSON. Manifest dan status setiap backup dicatat di
  tabel `backups` (02): path, ukuran_bytes, schema_version, checksum, jenis,
  status, created_at.
- Setelah backup otomatis sukses, file di luar retensi dihapus dan kejadian
  dicatat.

### Backup Manual

- Menu Backup → "Simpan Salinan" → export ke folder pilihan user (file
  picker) atau share (`share_plus`).
- **Nama file**: `ovapos-backup-YYYYMMDD-HHMMSS.db.enc`.
- Password opsional:
  - Tanpa password: file tetap terenkripsi dengan kunci perangkat
    (SQLCipher). "Tanpa password" berarti tanpa password tambahan, BUKAN
    tanpa enkripsi.
  - Dengan password: file dienkripsi AES-256-GCM, kunci diturunkan dengan
    Argon2id (salt + nonce disimpan di header file). Password TIDAK disimpan.
- Backup manual selalu disertai manifest dan checksum.

### Format File & Manifest

File database terenkripsi + manifest JSON bersebelahan:

```json
{
  "format": "ovapos-backup",
  "format_version": 1,
  "schema_version": 1,
  "app_version": "1.0.0",
  "device_id": "dev-8f2a",
  "created_at": "2026-12-23T03:15:00Z",
  "created_at_local": "2026-12-23T10:15:00+07:00",
  "db_file": "ovapos-backup-20261223-101500.db.enc",
  "db_size_bytes": 12345678,
  "checksum_sha256": "9f2c…",
  "encryption": { "mode": "device_key" },
  "counts": {
    "transactions": 1024,
    "products": 320,
    "customers": 85,
    "staff": 6
  }
}
```

`checksum_sha256` = hash file terenkripsi final (dapat diverifikasi tanpa
mendekripsi). `encryption.mode` = `device_key` atau `password`.

### Backup Google Drive (Opsional, M2)

- OAuth 2.0 memakai akun merchant sendiri, scope minimal
  (`drive.file`), token disimpan di secure storage.
- Upload ke folder "OvaPOS Backups" (ID folder di-cache di setting; toggle
  `backup.drive_enabled` di 10).
- **Wajib dienkripsi AES-256-GCM sebelum upload** dengan password yang
  diatur user; kunci diturunkan Argon2id. Password TIDAK disimpan di
  perangkat. Opsi "ingat password" hanya lewat secure storage dengan
  peringatan eksplisit.
- Daftar backup terakhir: tanggal, ukuran, device_id, versi skema; unduh
  untuk restore.
- Bila password hilang, backup Drive tidak dapat di-restore (tidak ada
  recovery); tampilkan peringatan saat membuat password.
- Token expired: refresh sekali; bila gagal, minta re-auth (edge case di
  bawah).

### Backup ke Backend OvaPOS (Opsional, M3)

Prefix `/api/v1`, auth token perangkat (Sanctum; rujuk 01 dan 03).

| Method | Path | Fungsi | Status |
|---|---|---|---|
| POST | /backups | Upload file + metadata | Stub, penuh M3 |
| GET | /backups | List backup milik user/device | Stub, penuh M3 |
| GET | /backups/{id}/download | Unduh untuk restore | Stub, penuh M3 |

Perilaku stub: route terdaftar dan auth divalidasi; `GET /backups`
mengembalikan `{"data": []}`, `POST` dan `download` mengembalikan
`501` dengan `{"error":"not_implemented","message":"Backup cloud tersedia
pada M3."}`. Skema request/response didokumentasikan di Scramble agar tidak
berubah saat M3.

### Restore

Sumber: file lokal, Google Drive, atau backend. Validasi sebelum menyentuh DB aktif:

1. Baca manifest; verifikasi `format`, `checksum_sha256`, dan file dapat
   didekripsi.
2. Tampilkan **preview**: tanggal backup, jumlah transaksi, produk, pelanggan,
   staff, ukuran file, versi skema, device_id.
3. Skema:
   - `schema_version` backup > versi app → **TOLAK**: "Backup dibuat
     aplikasi versi lebih baru. Perbarui aplikasi terlebih dahulu."
     (rujuk 13 B1).
   - `schema_version` backup ≤ versi app → terima, jalankan migrasi otomatis
     setelah restore.
4. Tolak bila ada shift aktif ("Tutup shift terlebih dahulu.") atau keranjang
   berisi ("Selesaikan atau kosongkan keranjang terlebih dahulu.").
5. Konfirmasi ganda: ketik `RESTORE` **dan** PIN owner (`backup.restore`,
   03). Restore data yang lebih lama menimpa data saat ini setelah
   konfirmasi (rujuk 13 B2).
6. Proses:
   1. Buat backup keselamatan DB saat ini (`ovapos-pre-restore-*.db.enc`).
   2. Tutup koneksi DB dan hentikan job cetak/sync.
   3. Dekripsi ke file sementara; jalankan `integrity_check` dan cek skema.
   4. Ganti file DB secara atomik.
   5. Jalankan migrasi bila versi backup lebih lama.
   6. Reset state aplikasi (reload settings, sesi, cache) dan arahkan ke login.
7. Bila langkah mana pun gagal: kembalikan DB lama dari backup keselamatan,
   tampilkan error, dan catat kegagalan.
8. Audit log `backup.restore` ditulis ke DB hasil restore dan ke file log
   eksternal (agar tetap ada bila DB hasil restore korup).

Backup keselamatan disimpan minimal 7 hari setelah restore sukses.

### Export Data

Bukan backup (tidak dapat di-restore), hanya baca:

- XLSX multi-sheet: `products`, `transactions`, `transaction_items`,
  `payments`, `refunds`, `customers`, `staff`, `stock_movements`, `shifts`,
  `cash_movements`.
- Header: nama toko, periode, dicetak oleh, tanggal. Filter periode opsional
  (default semua data).
- Header tiap sheet: kolom sesuai 02 (nama field sama), uang integer,
  waktu UTC ISO-8601 + kolom waktu lokal opsional.
- Nama file: `ovapos-export-YYYYMMDD-HHMMSS.xlsx`.
- Peringatan eksplisit: file export **plaintext**; jangan dibagikan sembarangan.
- Export tidak pernah otomatis diunggah.

### Keamanan

- File backup selalu terenkripsi (SQLCipher atau AES-256-GCM).
- JANGAN pernah upload backup tanpa enkripsi berbasis password.
- Password backup tidak disimpan plaintext; kunci perangkat hanya di secure
  storage/keystore OS.
- Checksum diverifikasi sebelum restore.
- Audit setiap backup, upload, download, export, dan restore.

### Audit

Aksi: `backup.create` (auto/manual), `backup.upload_drive`,
`backup.download_drive`, `backup.restore`, `backup.export`,
`backup.delete` (retensi), `backup.fail`.
Isi: user (atau sistem), sumber/tujuan, ukuran, versi skema, hasil, alasan
(restore), perangkat, waktu.

### Edge Cases

| Skenario | Perilaku |
|---|---|
| Storage penuh saat backup | Gagal dengan pesan "Penyimpanan penuh. Backup gagal, data asli aman."; file parsial dihapus; baris `backups` dicatat status `gagal` + pesan; backup lama tidak dihapus |
| File backup korup | Checksum gagal → "File backup rusak atau tidak lengkap."; restore dibatalkan |
| Restore saat shift aktif | Ditolak; minta tutup shift |
| Restore saat keranjang berisi | Ditolak; minta selesaikan/kosongkan (hold tidak dihitung aman) |
| Password backup salah | Maks 3 percobaan, lalu kembali; tidak ada perubahan data |
| Drive token expired | Refresh 1×; gagal → dialog re-auth; backup lokal tetap ada dan dapat diunggah ulang |
| Restore gagal di tengah | DB lama dikembalikan dari backup keselamatan; pesan jelas |
| Backup dari skema lebih baru | Ditolak sebelum restore (rujuk 13 B1) |
| Restore data lebih lama (overwrite) | Konfirmasi + PIN owner; backup data saat ini dibuat dulu (rujuk 13 B2) |
| Dua backup bersamaan (auto + manual) | Dikunci (mutex); yang kedua menunggu atau ditolak dengan pesan |
| Aplikasi ditutup saat backup | File sementara dihapus saat start berikutnya; backup dianggap gagal |

## Aturan Bisnis

1. Backup selalu konsisten dan terenkripsi; tidak ada backup plaintext.
2. Retensi otomatis 7 file; backup terakhir tidak pernah dihapus.
3. Upload cloud wajib enkripsi dengan password user, bukan kunci perangkat.
4. Restore wajib preview, validasi skema, konfirmasi ganda, dan backup keselamatan.
5. Restore dari versi skema lebih baru selalu ditolak.
6. Restore tidak boleh berjalan saat shift aktif atau keranjang berisi.
7. Semua backup/restore/export tercatat di audit log.
8. Export bukan backup dan tidak dapat di-restore.

## Contoh Kasus

**Kasus 1 — Backup otomatis harian.**
Input: app dibuka 23/12 pukul 09:00 (backup terakhir 22/12 08:10).
Output: `ovapos-auto-20261223-090005.db.enc` + manifest dibuat; backup tertua
(ke-8) dihapus; membuka app lagi pukul 15:00 tidak membuat backup baru.

**Kasus 2 — Restore dari backup skema lebih baru.**
Input: app schema v1, backup schema v2.
Output: preview tampil, tombol restore nonaktif, pesan "Perbarui aplikasi
terlebih dahulu."; database aktif tidak tersentuh.

**Kasus 3 — Upload Drive gagal karena token.**
Input: token expired saat upload.
Output: refresh gagal → dialog re-auth; file lokal tetap tersimpan; setelah
login ulang, upload diulang dengan checksum yang sama (tidak menggandakan
file).

**Kasus 4 — Restore gagal di tengah.**
Input: file lolos checksum tetapi `integrity_check` gagal setelah dekripsi.
Output: DB lama dikembalikan, pesan "Restore gagal, data lama dipulihkan.",
audit `backup.fail` dicatat.

**Kasus 5 — Restore di perangkat bersih.**
Input: perangkat baru tanpa data, file `ovapos-backup-20261223-101500.db.enc`
+ manifest dipilih.
Output: preview (tanggal, 1.024 transaksi, 320 produk, 85 pelanggan, 6 staff,
skema v1, device asal), checksum valid, ketik `RESTORE` + PIN owner → DB
diganti, migrasi bila perlu, state di-reset ke login, audit `backup.restore`;
backup keselamatan perangkat baru disimpan 7 hari.

## Acceptance Criteria

- [ ] Backup otomatis harian berjalan sekali per hari dan retensi 7 file.
- [ ] Backup selalu terenkripsi dan memiliki manifest + checksum.
- [ ] Nama file sesuai format yang ditentukan.
- [ ] Backup manual dapat disimpan ke folder pilihan atau dibagikan.
- [ ] Upload Drive menolak file tanpa enkripsi password.
- [ ] Endpoint backend (stub) terdaftar, terautentikasi, dan terdokumentasi.
- [ ] Restore menampilkan preview dan menolak skema lebih baru.
- [ ] Restore menolak saat shift aktif atau keranjang berisi.
- [ ] Restore meminta ketik `RESTORE` + PIN.
- [ ] Restore gagal mengembalikan DB lama.
- [ ] Export XLSX berisi 7 sheet yang ditentukan dan diberi peringatan plaintext.
- [ ] Semua aksi backup/restore/export masuk audit log.
- [ ] Edge case di atas diuji, termasuk storage penuh dan file korup.

## Referensi

- 02-database.md, 03-auth-permissions-audit.md
- 05-inventory-purchasing.md, 09-reports-dashboard.md
- 10-settings.md, 11-shift-cash.md
- 13-edge-cases.md, 14-milestones.md, 15-cpanel-deployment.md
