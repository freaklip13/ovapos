# 03 — Auth, Permission & Audit Log

## Tujuan

Menetapkan cara pengguna masuk ke OvaPOS (PIN lokal, token backend),
pembatasan akses per peran, mekanisme persetujuan manager, dan pencatatan
jejak audit yang tidak bisa dihapus diam-diam. Dokumen ini adalah acuan untuk
semua fitur yang memiliki aksi sensitif.

## Ruang Lingkup

- Dibahas: login PIN, sesi & idle timeout, multi-user satu tablet, permission
  matrix, approval PIN manager, audit log, auth backend Sanctum.
- Tidak dibahas: CRUD staff (04), detail UI void/refund (07), shift (11),
  deploy backend (15), skema tabel lengkap (02).

## Spesifikasi

### Peran dan Kode Permission

Tiga peran sistem: `owner`, `manager`, `kasir`. Permission disimpan per peran
di tabel `permissions` (02) dengan kode `domain.aksi`, contoh
`transaction.void`. Peran `owner` memiliki semua permission dan tidak dapat
dihapus.

### Login PIN (Offline)

- Input: `username` + `PIN` 4–6 digit numerik (keypad, tampilan masked).
- PIN di-hash **argon2id** (default) atau **bcrypt cost ≥ 12**. JANGAN pernah
  menyimpan PIN plaintext, JANGAN mengirim PIN ke backend.
- Validasi: user ada, `is_active = 1`, `deleted_at IS NULL`, PIN cocok.
- Pesan gagal selalu sama: "Username atau PIN salah." (tidak membocorkan
  username mana yang ada).
- Setelah sukses: `last_login_at` diperbarui, sesi lokal dibuat, audit
  `auth.login` dicatat.

### Sesi Lokal

| Aspek | Aturan |
|---|---|
| Idle timeout | Default 15 menit, dapat diubah di setting `session.idle_timeout_menit` (min 5, maks 120) |
| Foreground | Timer idle berjalan; reset pada setiap interaksi |
| Background | Waktu dihitung absolut; kembali setelah melewati timeout → minta PIN |
| Re-auth | Aksi sensitif selalu minta PIN (manager/owner), bahkan sesi aktif |
| Logout | Manual atau timeout; keranjang kosong wajib disimpan sebagai `hold` bila ada isi |
| Sesi backend | Token Sanctum terpisah dari sesi lokal; expired backend tidak menghentikan kasir offline |

Notifikasi 60 detik sebelum auto-logout ditampilkan ("Sesi berakhir dalam 1
menit").

### Multi-user dalam Satu Tablet

- Menu "Ganti Pengguna" tersedia tanpa logout paksa.
- Bila keranjang berisi item: sistem menyimpan keranjang sebagai `hold`
  atas nama kasir pemilik, lalu meminta PIN pengguna baru.
- `transactions.kasir_id` = pengguna yang menekan checkout. Approval manager
  TIDAK mengubah `kasir_id`.
- Dua shift berbeda tidak boleh aktif pada saat yang sama di perangkat yang
  sama; shift aktif tetap milik kasir pembuka sampai ditutup.

### Permission Matrix

✓ = diizinkan, ✗ = ditolak, P = butuh PIN persetujuan manager/owner.

| Kode | Aksi | Kasir | Manager | Owner |
|---|---|---|---|---|
| auth.login | Login PIN | ✓ | ✓ | ✓ |
| product.view | Lihat produk | ✓ | ✓ | ✓ |
| product.create | Tambah produk | ✗ | ✓ | ✓ |
| product.edit | Edit produk/harga | ✗ | ✓ | ✓ |
| product.delete | Nonaktifkan produk | ✗ | ✓ | ✓ |
| category.manage | Kelola kategori | ✗ | ✓ | ✓ |
| modifier.manage | Kelola modifier | ✗ | ✓ | ✓ |
| customer.view | Lihat pelanggan | ✓ | ✓ | ✓ |
| customer.manage | Kelola pelanggan | ✓ | ✓ | ✓ |
| supplier.manage | Kelola supplier | ✗ | ✓ | ✓ |
| table.manage | Kelola meja | ✗ | ✓ | ✓ |
| stock.view | Lihat stok | ✓ | ✓ | ✓ |
| stock.adjust | Penyesuaian stok | P | ✓ | ✓ |
| stock.opname | Opname stok | P | ✓ | ✓ |
| purchase.order | Buat/ubah PO | ✗ | ✓ | ✓ |
| purchase.receive | Terima barang PO | ✗ | ✓ | ✓ |
| transaction.create | Buat transaksi | ✓ | ✓ | ✓ |
| transaction.view.own | Lihat transaksi sendiri | ✓ | ✓ | ✓ |
| transaction.view.all | Lihat semua transaksi | ✗ | ✓ | ✓ |
| transaction.reprint | Cetak ulang struk | ✓ | ✓ | ✓ |
| transaction.void | Void transaksi | P | ✓ | ✓ |
| transaction.refund | Refund | P | ✓ | ✓ |
| transaction.edit | Edit transaksi lunas | P | ✓ | ✓ |
| transaction.delete | Arsip/hapus transaksi | ✗ | P | ✓ |
| discount.apply | Diskon ≤ batas | ✓ | ✓ | ✓ |
| discount.above_limit | Diskon > batas | P | ✓ | ✓ |
| shift.open | Buka shift | ✓ | ✓ | ✓ |
| shift.close | Tutup shift | ✓ | ✓ | ✓ |
| cash.movement | Kas masuk/keluar | P | ✓ | ✓ |
| report.sales | Laporan penjualan | ✗ | ✓ | ✓ |
| report.profit | Laporan laba | ✗ | ✓ | ✓ |
| report.export | Export laporan | ✗ | ✓ | ✓ |
| audit.view | Lihat audit log | ✗ | ✓ | ✓ |
| staff.manage | Kelola staff & role | ✗ | ✗ | ✓ |
| settings.view | Lihat setting | ✗ | ✓ | ✓ |
| settings.manage | Ubah setting | ✗ | P | ✓ |
| backup.create | Backup manual | ✗ | ✓ | ✓ |
| backup.restore | Restore backup | ✗ | ✗ | ✓ |
| device.manage | Kelola device/token | ✗ | ✓ | ✓ |

Batas diskon default (`discount.limit_persen` / `discount.limit_nominal`)
= 0% dan Rp 0, artinya semua diskon kasir butuh PIN manager; contoh
konfigurasi longgar: 20% atau Rp 50.000 (mana yang lebih dulu tercapai).

### Approval PIN Manager

Notasi `P` pada kolom Kasir = aksi diizinkan hanya setelah approval PIN manager.

Alur wajib:

1. Kasir memicu aksi (contoh: Void transaksi).
2. Dialog menampilkan aksi, dampak (ringkasan uang), dan field **alasan**
   (wajib, 10–200 karakter).
3. Manager/owner memasukkan PIN di dialog (bukan login ulang).
4. Sistem memvalidasi: user aktif, memiliki permission `transaction.void`,
   PIN benar.
5. Bila valid: aksi dilanjutkan, audit log mencatat `actor_user_id` (kasir),
   `approver_user_id` (manager), dan alasan.
6. Bila ditolak: aksi batal tanpa perubahan data; pesan "Persetujuan ditolak."
7. PIN salah 3× dalam dialog: dialog ditutup dan menunggu 1 menit.

Approver tidak boleh sama dengan pelaku, kecuali owner. Aksi P di atas tanpa
approval = ditolak, bukan "dilanjutkan lalu dicatat".

### Audit Log

Tabel `audit_logs` bersifat **append-only**: tidak ada update/delete lewat
aplikasi, tidak dihapus saat transaksi diarsipkan.

| Field logis | Kolom DB (02) | Tipe | Wajib | Keterangan |
|---|---|---|---|---|
| timestamp | created_at | text UTC | ya | Waktu aksi |
| user_id | user_id | text | ya | Pelaku |
| action | aksi | text | ya | Kode aksi, contoh `transaction.void` |
| entity_type | entitas | text | ya | `transactions`, `products`, … |
| entity_id | entitas_id | text | ya | ID entitas |
| before_json | data_sebelum | text JSON | tidak | Snapshot sebelum |
| after_json | data_sesudah | text JSON | tidak | Snapshot sesudah |
| reason | reason | text | untuk aksi sensitif | Wajib 10–200 karakter |
| device_id | perangkat | text | ya | UUID perangkat |

Aksi yang WAJIB tercatat: login/logout, void, refund, hapus/arsip transaksi,
edit transaksi, diskon melebihi batas, approval PIN, ubah harga/HPP/produk,
hapus/nonaktifkan master data, penyesuaian & opname stok, buka/tutup shift,
kas masuk/keluar, ubah setting, backup & restore, revoke device/token,
perubahan role/staff.

Contoh payload `after_json`:

```json
{
  "reason": "Pelanggan membatalkan pesanan",
  "approver_user_id": "usr_mgr_01",
  "actor_user_id": "usr_kasir_02",
  "transaction": { "id": "trx_7c1e", "status": "void", "total": 45000 },
  "previous_status": "paid"
}
```

Query standar (filter yang wajib tersedia di viewer): rentang tanggal,
user, action, entity_type, entity_id, device_id. Manager/owner saja yang
dapat membuka viewer (`audit.view`); kasir menerima pesan "Akses ditolak."

Retensi: default 24 bulan, minimum 12 bulan, dikonfigurasi owner. Pembersihan
hanya dilakukan setelah backup sukses dan dicatat sebagai `audit.purge`.
Audit ikut tercakup dalam backup/restore (12).

### Auth Backend (Laravel Sanctum)

PIN tetap lokal; backend memakai **username/email + password** untuk admin web
dan token perangkat untuk mobile. Semua path di bawah prefix `/api/v1`.

| Method | Path | Auth | Request | Response sukses |
|---|---|---|---|---|
| POST | /auth/login | publik | `{username, password, device_uuid, device_name}` | `{token, expires_at, user}` |
| POST | /auth/logout | Bearer | `{device_uuid}` | `204` (token dicabut) |
| GET | /auth/me | Bearer | — | `{user, abilities}` |
| POST | /auth/refresh | Bearer | `{device_uuid}` | `{token, expires_at}` (token lama dicabut) |
| DELETE | /devices/{uuid} | Bearer manager | — | `204` (token perangkat dicabut) |

Aturan token:

- Token mobile long-lived: **1 tahun** (`expires_at`), ability dibatasi
  (contoh `device:sync`, `backup:upload`), disimpan terenkripsi di perangkat.
- Manager dapat mencabut token perangkat lain; perangkat yang dicabut
  menerima `401` dan harus login ulang.
- Rate limit login: 5 percobaan/menit per IP + username.
- Respons error: `401` "Username atau password salah.", `403` "Akun tidak
  aktif.", `423` "Terlalu banyak percobaan, coba lagi nanti."

### Penanganan Kasus Auth

| Kondisi | Perilaku |
|---|---|
| PIN salah 5× | Kunci 1 menit, lalu 5 menit, lalu 15 menit; audit `auth.login_failed` |
| Akun non-aktif | "Akun tidak aktif. Hubungi manager."; tidak membuat sesi |
| Sesi lokal expired | Kembali ke login; keranjang disimpan `hold` |
| Token backend expired/dicabut | Fitur cloud dimatikan, kasir tetap jalan offline; minta login ulang untuk sync |

## Aturan Bisnis

1. Tidak ada aksi sensitif tanpa audit log; bila penulisan audit gagal,
   aksi dibatalkan (satu transaksi DB).
2. PIN tidak pernah dikirim ke backend, ditampilkan, atau disimpan plaintext.
3. Permission dicek di service/repository, bukan hanya menyembunyikan tombol.
4. Approval manager wajib mencatat alasan; alasan kosong = ditolak.
5. Password/token tidak boleh muncul di log, crash report, atau export.
6. Audit log tidak dapat diedit atau dihapus dari UI mana pun.

## Contoh Kasus

**Kasus 1 — Void oleh kasir.**
Input: kasir menekan Void pada transaksi Rp 45.000. Output: dialog alasan +
PIN manager; manager memasukkan PIN valid; transaksi menjadi `void`, stok
dikembalikan, audit mencatat pelaku kasir, approver manager, alasan, snapshot
`before/after`.

**Kasus 2 — Audit log diskon besar.**
Input: kasir menerapkan diskon 30% (di atas batas) dan manager menyetujui
dengan PIN. Output: diskon diterapkan; audit `discount.above_limit` mencatat
pelaku kasir, approver manager, alasan, `data_sebelum`/`data_sesudah`
(diskon 0 → 30%, nominal Rp 0 → Rp 27.000), dan `device_id`. Tanpa approval,
diskon ditolak dan tidak ada perubahan.

## Acceptance Criteria

- [ ] PIN di-hash argon2id/bcrypt; tidak ada plaintext di DB maupun log.
- [ ] Idle timeout default 15 menit dan dapat dikonfigurasi 5–120 menit.
- [ ] Permission matrix di atas ditegakkan di service layer dan diuji.
- [ ] Semua aksi P memerlukan PIN approver dan alasan; tanpa itu ditolak.
- [ ] Audit log mencatat seluruh aksi wajib dengan field lengkap.
- [ ] Audit log append-only; tidak ada jalur update/delete.
- [ ] Endpoint Sanctum berjalan sesuai tabel, termasuk revoke dari device lain.
- [ ] PIN salah 5× mengunci sesuai backoff dan tidak membocorkan username.
- [ ] Sesi expired tidak menghilangkan keranjang (tersimpan `hold`).

## Referensi

- 02-database.md — tabel users, roles, permissions, audit_logs
- 04-master-data.md — staff & role
- 07-transactions.md — void/refund/edit
- 11-shift-cash.md, 12-backup-restore.md
- 13-edge-cases.md, 14-milestones.md, 15-cpanel-deployment.md
