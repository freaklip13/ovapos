# 10 — Pengaturan (Toko, Pajak, Diskon, Voucher, dll)

## Tujuan

Mendefinisikan seluruh pengaturan OvaPOS beserta tipe, default, validasi, dan
dampaknya ke fitur lain. Pengaturan disimpan key-value di tabel `settings`,
dibaca lewat `SettingsService`, dan berlaku langsung tanpa restart.

## Ruang Lingkup

- Dibahas: grup Toko, Struk, Pajak, Diskon, Voucher, Pembayaran, Printer,
  Umum, Stok, Meja; aturan SettingsService, audit, dan backup cloud opsional.
- Tidak dibahas: detail CRUD master data (04), tata letak struk (08), shift
  (11), deploy backend (15).

## Spesifikasi

Semua nilai disimpan JSON di `settings.value`; key di bawah adalah kontrak.
Uang `integer` Rupiah, persen `integer` basis point (1100 = 11%).

### Toko

| Key | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| store.nama | text | "OvaPOS" | 1–100, wajib | Struk, PDF, header laporan |
| store.alamat | text | "" | Maks 255 | Struk, PDF |
| store.telepon | text | "" | Maks 30 | Struk, PDF |
| store.email | text | "" | Format email, maks 100 | Struk (toggle), PDF |
| store.npwp | text | "" | Format NPWP, 15–20 digit | Struk (toggle), PDF |
| store.logo_path | text | null | PNG/JPG, resize maks 512×512, ≤ 200 KB | Struk (bitmap), PDF |

### Struk

| Key | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| receipt.header_text | text | "" | Maks 100 | Baris atas struk |
| receipt.footer_text | text | "" | Maks 100 | Baris bawah struk |
| receipt.thanks_text | text | "Terima kasih" | Maks 60 | Struk |
| receipt.show_logo | bool | true | — | Struk |
| receipt.show_customer | bool | false | — | Struk |
| receipt.show_qr | bool | false | — | Struk |
| receipt.show_alamat | bool | true | — | Struk |
| receipt.show_telepon | bool | true | — | Struk |
| receipt.show_email | bool | false | — | Struk |
| receipt.show_npwp | bool | false | — | Struk |
| receipt.qr_mode | enum | `qris_statis` | `qris_statis`, `link_verifikasi` | Jenis QR di struk |

`link_verifikasi` hanya aktif bila backend terhubung (online).

### Pajak

| Key / Entitas | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| tax.enabled | bool | true | — | Checkout |
| tax.default_id | text | PPN | Harus pajak aktif | Checkout |
| taxes.nama | text | "PPN" | 1–50, unik | Struk, laporan |
| taxes.persen | integer | 1100 | 0–10000 | Perhitungan |
| taxes.tipe | enum | `exclusive` | `inclusive`, `exclusive` | Perhitungan |
| taxes.urutan | integer | 0 | ≥ 0 | Tampilan |
| taxes.is_active | bool | true | Maks 5 pajak aktif | Checkout |

PPN 11% disediakan sebagai data awal. Perubahan pajak dicatat di audit log
dan hanya berlaku untuk transaksi baru (snapshot di transaksi lama).

### Diskon

| Key | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| discount.enabled | bool | true | — | Tombol diskon |
| discount.limit_persen | integer | 0 | 0–10000 | Batas diskon kasir |
| discount.limit_nominal | integer | 0 | ≥ 0 | Batas diskon kasir |

Aturan batas: diskon dianggap melebihi batas bila persentase > `limit_persen`
ATAU nominal > `limit_nominal`. Nilai `0` berarti semua diskon kasir butuh
approval manager (default). Contoh konfigurasi longgar: 2000 (20%) dan
50.000. Semua diskon di atas batas wajib PIN manager + audit (03).

### Voucher

CRUD voucher (`vouchers`) dengan validasi:

| Field | Tipe | Wajib | Validasi |
|---|---|---|---|
| kode | text | ya | Unik, 4–20, huruf besar/angka, tanpa spasi |
| nama | text | ya | 1–100 |
| tipe | enum | ya | `persen` atau `nominal` |
| nilai | integer | ya | > 0; persen ≤ 10000 |
| min_belanja | integer | ya | ≥ 0, default 0 |
| max_diskon | integer | tidak | ≥ 0; dipakai untuk tipe persen |
| kuota | integer | tidak | ≥ 1; null = tanpa batas |
| maks_per_pelanggan | integer | ya | ≥ 1, default 1 |
| mulai_at / selesai_at | text UTC | tidak | mulai ≤ selesai |
| produk/kategori terbatas | relasi | tidak | Kosong = semua produk |
| is_active | bool | ya | Default true |

Validasi saat dipakai: voucher aktif, dalam periode, kuota tersedia, batas per
pelanggan belum tercapai, min belanja terpenuhi, ada produk yang memenuhi
pembatasan, dan hanya 1 voucher per transaksi. Pemakaian dicatat
(`voucher_usages`, migrasi berikutnya) dan `vouchers.terpakai` bertambah dalam
transaksi DB yang sama dengan checkout.

### Pembayaran

| Key | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| payment.tunai_enabled | bool | true | Minimal 1 metode aktif | Checkout |
| payment.qris_enabled | bool | true | — | Checkout |
| payment.qris_static_image | text | null | PNG/JPG, maks 1 MB | Layar & struk QRIS statis |
| qris.merchant_name | text | "Toko Ova" | Maks 100 | Nama merchant pada QRIS |
| cash.denominations | text JSON | [100000,50000,20000,10000,5000,2000,1000,500,200,100] | Array integer > 0 | Tombol cepat tunai & hitung drawer |
| payment.qris_mode | enum | `statis` | `statis`, `dinamis` (butuh online) | Checkout |
| payment.transfer_enabled | bool | true | — | Checkout |
| payment.bank_nama | text | "" | Maks 50 | Layar transfer |
| payment.bank_nomor | text | "" | Maks 34 | Layar transfer |
| payment.bank_pemilik | text | "" | Maks 100 | Layar transfer |
| payment.kartu_enabled | bool | false | — | Checkout |
| payment.online_enabled | bool | true | — | Checkout marketplace |
| payment.piutang_enabled | bool | true | — | Checkout |
| payment.cash_drawer_auto | bool | true | — | Buka drawer saat tunai (11) |

Biaya admin per metode (opsional) hanya informasi estimasi yang ditampilkan di
layar pembayaran pada MVP; tidak ditambahkan ke total transaksi (TBD bila
penyedia memungut otomatis).

### Printer

| Key | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| printer.active_id | text | null | Device tersimpan | Struk |
| printer.kitchen_id | text | null | Device tersimpan, boleh sama | Kitchen ticket |
| printer.paper_width | integer | 58 | 58 atau 80 | Layout struk (08) |
| printer.auto_print_struk | bool | true | — | Cetak otomatis |
| printer.auto_print_kitchen | bool | true | — | Kitchen ticket |
| printer.auto_reconnect | bool | true | — | Koneksi saat start |

Pairing dan test print mengikuti 08.

### Umum

| Key | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| session.idle_timeout_menit | integer | 15 | 5–120 | Auto-logout (03) |
| format.tanggal | enum | `DD/MM/YYYY` | `DD/MM/YYYY`, `YYYY-MM-DD` | Semua tampilan |
| format.mata_uang | enum | `IDR` | Tetap `IDR` di MVP | Semua uang |
| bahasa | enum | `id` | Tetap `id` di MVP | UI |
| store.timezone | enum | `Asia/Jakarta` | `Asia/Jakarta` (WIB), `Asia/Makassar` (WITA), `Asia/Jayapura` (WIT) | Batas hari laporan |
| pembulatan.mode | enum | `none` | `none`, `up_100`, `down_100`, `nearest_100` | Total transaksi (06) |
| transaction.tax_base_include_service | bool | true | — | Service charge masuk dasar pajak |
| hold.ttl_jam | integer | 24 | 1–72 | Hold order |
| shift.selisih_threshold | integer | 50000 | ≥ 0 | PIN manager saat \|selisih\| melebihi nilai ini |
| cash.out_threshold | integer | 500000 | ≥ 0 | PIN manager untuk cash out besar |
| shift.enabled | bool | true | — | Menu buka/tutup shift & kas |
| service_charge.persen | integer | 0 | 0–10000 | Service charge saat checkout |
| audit.retention_bulan | integer | 24 | ≥ 12 | Retensi audit log |
| backup.drive_enabled | bool | false | — | Menu backup Google Drive |
| loyalty.enabled | bool | false | — | Fitur member, poin, tier |

### Stok

| Key | Tipe | Default | Validasi | Dampak |
|---|---|---|---|---|
| stock.allow_negative | bool | false | — | Checkout (05) |
| stock.adjust_threshold | integer | 100000 | ≥ 0 | Approval penyesuaian |
| stock.opname_threshold_persen | integer | 10 | 0–100 | Approval opname |
| purchase.hpp_method | enum | `last_cost` | `last_cost`, `weighted_average` | HPP pembelian |
| bom.insufficient_policy | enum | `tolak` | `tolak`, `peringatan` | Checkout F&B |

### Meja (F&B)

CRUD meja mengikuti validasi 04 (nomor unik per area, kapasitas ≥ 0, status
sistem). Setting tambahan:

| Key | Tipe | Default | Dampak |
|---|---|---|---|
| table.manual_input | bool | true | Izinkan input nomor meja manual saat Dine In |
| table.urutan_tampil | integer per meja | 0 | Urutan grid meja |

### SettingsService

- Akses hanya lewat `SettingsService` (repository), JANGAN baca tabel dari
  widget.
- Cache in-memory; load sekali saat start, invalidasi saat ada perubahan.
- Typed getter dengan default; nilai tidak valid dikembalikan ke default dan
  dicatat sebagai warning (bukan crash).
- Write-through: validasi → simpan DB → update cache → notify listener.
- Perubahan langsung berlaku pada layar dan transaksi berikutnya.
- Key tidak dikenal diabaikan (forward-compatible).
- Permission: `settings.view` untuk membaca layar, `settings.manage` untuk
  mengubah (03).

### Audit Log Setting

Wajib dicatat (`data_sebelum`/`data_sesudah`): pajak (tarif/tipe/aktif),
diskon (batas/enabled), pembulatan, voucher (CRUD & perubahan), konfigurasi
metode pembayaran, `purchase.hpp_method`, dan `stock.allow_negative`.

Perubahan kosmetik (footer struk, urutan meja) tidak wajib, tetapi tetap
disarankan.

### Backend (Opsional)

Sebagian setting dapat dicerminkan ke cloud untuk multi-device di masa depan.
Pada versi ini **single-device**: setting lokal adalah source of truth, dan
konflik multi-device TBD (di luar MVP).

## Aturan Bisnis

1. Semua setting dibaca lewat service dengan cache; tidak ada akses tabel
   langsung dari UI.
2. Default wajib tersedia meskipun key belum pernah ditulis.
3. Perubahan berlaku langsung, tanpa restart.
4. Setting berdampak keuangan wajib audit log.
5. Pajak, diskon, dan pembulatan yang diubah TIDAK mengubah transaksi lama.
6. Minimal satu metode pembayaran aktif; QRIS dinamis hanya bila online.
7. Voucher hanya satu per transaksi dan tidak boleh dipakai melebihi kuota.
8. Key baru harus backward-compatible; jangan menghapus key yang masih dipakai.

## Contoh Kasus

**Kasus 1 — Ubah tarif PPN saat toko buka.**
Input: PPN 11% → 12% pukul 14:00.
Output: transaksi sebelum 14:00 tetap memakai 11% (snapshot); transaksi
berikutnya memakai 12%; audit log mencatat nilai lama dan baru.

**Kasus 2 — Voucher kadaluarsa.**
Input: kode `DISKON15` dipakai setelah `selesai_at`.
Output: "Voucher sudah kadaluarsa."; diskon tidak diterapkan; kuota tidak
berkurang.

**Kasus 3 — Batas diskon kasir 0%.**
Input: kasir memberi diskon Rp 10.000 tanpa approval.
Output: dialog PIN manager wajib muncul; tanpa approval diskon ditolak.

## Acceptance Criteria

- [ ] Semua key di atas ada dengan default dan validasi yang diuji.
- [ ] Perubahan setting berlaku tanpa restart.
- [ ] Setting tidak valid kembali ke default tanpa crash.
- [ ] Pajak/diskon/pembulatan berubah hanya untuk transaksi baru.
- [ ] Voucher memvalidasi periode, kuota, per pelanggan, min belanja, produk.
- [ ] Logo toko diresize maksimal 512×512.
- [ ] Printer 58/80 dan printer dapur dapat dipilih dari device tersimpan.
- [ ] Timezone memengaruhi batas hari laporan.
- [ ] Perubahan setting finansial tercatat di audit log.
- [ ] Minimal satu metode pembayaran tetap aktif.

## Referensi

- 02-database.md, 03-auth-permissions-audit.md, 04-master-data.md
- 05-inventory-purchasing.md, 06-sales-checkout.md
- 08-printing.md, 09-reports-dashboard.md, 11-shift-cash.md
- 13-edge-cases.md, 14-milestones.md
