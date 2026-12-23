# 04 — Master Data

## Tujuan

Mendefinisikan field, validasi, aturan unik, dan kebijakan hapus/edit untuk
seluruh data induk OvaPOS (produk, varian, kategori, modifier, combo,
pelanggan, tier, staff, supplier, meja, setting). Master data adalah sumber
kebenaran yang dipakai transaksi, stok, dan laporan.

## Ruang Lingkup

- Dibahas: entitas master, field, validasi, aturan hapus, import CSV.
- Tidak dibahas: transaksi (06–07), mutasi stok/PO (05), permission detail
  (03), skema fisik tabel (02).
- Semua waktu `text` UTC ISO-8601; semua uang `integer` Rupiah; semua ID
  UUID (02).

## Spesifikasi

### Products

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nama | text | ya | — | 1–100 karakter, trim |
| sku | text | ya | — | 1–32, `[A-Z0-9-_.]`, unik (case-insensitive) |
| barcode | text | tidak | null | digit 8–14, unik bila diisi |
| category_id | text FK | tidak | null | Harus kategori aktif |
| gambar_path | text | tidak | null | JPG/PNG, maks 800×800 px, dikompres ≤ 200 KB |
| harga_modal | integer | ya | 0 | ≥ 0 |
| harga_jual | integer | ya | 0 | ≥ 0; < harga_modal hanya peringatan |
| satuan | text | ya | `pcs` | `pcs`, `kg`, `gram`, `ml`, `liter`, `layanan` |
| stok | integer | ya | 0 | Satuan terkecil; read-only bila punya varian |
| min_stok | integer | ya | 0 | ≥ 0 |
| is_active | integer | ya | 1 | 0/1 |
| is_bahan_baku | integer | ya | 0 | 0/1; untuk BOM (05) |
| deleted_at | text | tidak | null | Soft delete |

Aturan: SKU unik per toko; harga jual boleh lebih kecil dari modal tetapi
ditampilkan peringatan "Harga jual di bawah HPP"; hapus hanya boleh bila
belum punya transaksi/mutasi/PO, selain itu nonaktifkan; edit harga berlaku
untuk item baru di keranjang, item yang sudah ada memakai harga saat
ditambahkan; gambar lama dihapus dari storage setelah gambar baru tersimpan.

### Product Variants

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| product_id | text FK | ya | — | Produk induk aktif |
| nama | text | ya | — | 1–50, unik per produk (contoh S/M/L) |
| sku | text | ya | — | Unik global per toko |
| barcode | text | tidak | null | Unik bila diisi |
| harga_jual | integer | tidak | null | Null = memakai harga induk; ≥ 0 |
| harga_modal | integer | tidak | null | Null = memakai HPP induk |
| is_active | integer | ya | 1 | 0/1 |
| deleted_at | text | tidak | null | Soft delete |

Aturan: stok varian dilacak melalui `stock_movements.variant_id` (02) dan
stok induk = jumlah varian (read-only); varian dengan riwayat transaksi tidak
boleh dihapus; minimal satu varian aktif bila produk bertipe varian.

### Categories

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nama | text | ya | — | 1–50, unik |
| urutan | integer | ya | 0 | ≥ 0 |
| warna_label | text | tidak | null | Hex `#RRGGBB` |
| is_active | integer | ya | 1 | 0/1 |
| deleted_at | text | tidak | null | Soft delete |

Aturan: kategori yang masih memiliki produk aktif tidak boleh dihapus;
nonaktifkan kategori menyembunyikan produknya dari filter, bukan menghapus.

### Modifier Groups & Modifiers

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| grup.nama | text | ya | — | 1–50, unik (contoh Level Pedas) |
| grup.is_required | integer | ya | 0 | 0/1 |
| grup.min_pilih | integer | ya | 0 | ≥ 0, ≤ max_pilih |
| grup.max_pilih | integer | ya | 1 | ≥ 1, ≤ jumlah modifier |
| modifier.nama | text | ya | — | 1–50, unik per grup |
| modifier.harga_tambahan | integer | ya | 0 | ≥ 0 |
| modifier.is_active | integer | ya | 1 | 0/1 |

Aturan: pilihan 0–5 per grup; grup wajib memblokir tambah ke keranjang bila
min_pilih belum terpenuhi; modifier yang pernah dipakai tidak dihapus
(snapshot di `transaction_item_modifiers`), hanya nonaktif.

### Product Combos

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nama | text | ya | — | 1–100 |
| harga_bundle | integer | ya | 0 | ≥ 0 |
| komponen[].product_id | text FK | ya | — | Produk aktif |
| komponen[].variant_id | text FK | tidak | null | Varian milik produk |
| komponen[].qty | integer | ya | 1 | > 0 |

Aturan: minimal 1 komponen; combo tidak boleh berisi dirinya sendiri
(deteksi siklus); stok dikurangi dari komponen (bukan combo); harga item di
struk memakai porsi bundle (TBD detail alokasi di 06).

### Customers

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nama | text | ya | — | 1–100 |
| telepon | text | tidak | null | Normalisasi E.164 (`+62812…`), unik bila diisi |
| alamat | text | tidak | null | Maks 255 |
| catatan | text | tidak | null | Maks 500 |
| tanggal_lahir | text | tidak | null | Tanggal `YYYY-MM-DD`, tidak di masa depan |
| tier_id | text FK | tidak | null | Default tier "Reguler" |
| poin | integer | ya | 0 | ≥ 0 |
| consent_pdp | integer | ya | 0 | 0/1; wajib untuk promosi/notifikasi |
| deleted_at | text | tidak | null | Soft delete bila punya riwayat |

Aturan: pelanggan default "Pelanggan Umum" tidak boleh dihapus; tanpa
`consent_pdp = 1` data tidak boleh dipakai untuk promosi; telepon
dinormalisasi sebelum cek unik; pelanggan dengan transaksi hanya di-soft
delete.

### Customer Tiers

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nama | text | ya | — | Unik: Reguler/Bronze/Silver/Gold |
| diskon_persen | integer | ya | 0 | Basis point, 0–10000 |
| minimal_transaksi | integer | ya | 0 | ≥ 0 |
| minimal_poin | integer | ya | 0 | ≥ 0 |

Aturan: tier "Reguler" wajib ada sebagai fallback; kenaikan tier otomatis
berdasarkan total belanja/poin, penurunan hanya bila setting mengizinkan.

### Staff

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nama | text | ya | — | 1–100 |
| username | text | ya | — | 3–32, unik, huruf/angka/underscore |
| pin_hash | text | ya | — | argon2id/bcrypt (03), tidak pernah ditampilkan |
| role_id | text FK | ya | role `kasir` | Role valid |
| is_active | integer | ya | 1 | 0/1 |
| deleted_at | text | tidak | null | Soft delete bila punya transaksi |

Aturan: minimal satu owner aktif; user tidak boleh menonaktifkan dirinya
sendiri; staff dengan transaksi hanya nonaktif; reset PIN oleh owner
menghasilkan PIN sementara yang wajib diganti saat login berikutnya.

### Suppliers

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nama | text | ya | — | 1–100, unik (case-insensitive) |
| kontak | text | tidak | null | Nama/nomor PIC |
| alamat | text | tidak | null | Maks 255 |
| catatan | text | tidak | null | Maks 500 |
| is_active | integer | ya | 1 | 0/1 |

Aturan: supplier dengan PO hanya dinonaktifkan, tidak dihapus.

### Tables (F&B)

| Field | Tipe | Wajib | Default | Validasi |
|---|---|---|---|---|
| nomor | text | ya | — | Unik per area (contoh A1, B2) |
| kapasitas | integer | ya | 0 | ≥ 0 |
| area | text | tidak | null | Maks 50 |
| status | text | ya | `kosong` | `kosong`, `terisi`, `reserved` |
| is_active | integer | ya | 1 | 0/1 |

Aturan: status `terisi` hanya diisi sistem saat ada transaksi dine-in aktif;
kembali `kosong` saat transaksi selesai/void; meja `terisi` tidak boleh
dinonaktifkan atau dihapus.

### Settings

Key-value (`settings.key` PK, `value` JSON). Key wajib per milestone:

| Key | Contoh nilai | Milestone |
|---|---|---|
| store.nama | "OvaPOS Cabang 1" | M1 |
| store.alamat | "Jl. …" | M1 |
| store.telepon | "+62812…" | M1 |
| store.logo_path | "…/logo.png" | M1 |
| store.timezone | "Asia/Jakarta" | M1 |
| receipt.footer_text | "Terima kasih" | M1 |
| printer.paper_width | 58 atau 80 | M1 |
| tax.enabled / taxes.persen / taxes.tipe | true / 1100 / exclusive | M1 |
| discount.limit_persen / limit_nominal | 0 / 0 | M1 |
| session.idle_timeout_menit | 15 | M1 |
| stock.allow_negative | false | M1 |
| payment.qris_static_image / qris.merchant_name | "…/qris.png" / "Toko Ova" | M1 |
| shift.enabled | true | M2 |
| cash.denominations | [100000, 50000, …] | M2 |
| stock.opname_threshold_persen | 10 | M2 |
| purchase.hpp_method | last_cost atau weighted_average | M2 |
| audit.retention_bulan | 24 | M2 |
| backup.drive_enabled | false | M2 |
| loyalty.enabled | false | M3 |
| bom.insufficient_policy | tolak atau peringatan | M3 |
| service_charge.persen | 0 (basis point) | M2 |

Aturan: key yang tidak dikenal diabaikan (forward-compatible); nilai
divalidasi saat ditulis; perubahan setting dicatat di audit log; setting
hanya dibaca lewat service, bukan langsung dari widget. Daftar lengkap key,
default, validasi, dan dampak ada di 10-settings.md. Tabel di sini adalah
ringkasan; jika berbeda, 10 adalah acuan.

### Aturan Lintas Entitas

1. SKU unik per toko; perbandingan case-insensitive setelah trim.
2. `harga_modal` dan `harga_jual` adalah integer ≥ 0; JANGAN float.
3. Edit harga produk TIDAK mengubah transaksi lama (snapshot di 02).
4. Produk yang pernah terjual hanya dinonaktifkan; hard delete hanya untuk
   data tanpa referensi.
5. Nama unik (kategori, supplier, tier) dibandingkan case-insensitive.
6. Semua perubahan master data yang sensitif (harga, HPP, hapus) dicatat di
   audit log (03).
7. Master data yang nonaktif tidak muncul di pencarian kasir, tetapi tetap
   tampil di riwayat dan laporan.
8. Gambar disimpan lokal dengan nama file `{id}.jpg`; maksimal 1 gambar per produk.

### Import CSV Produk

- Format UTF-8, delimiter koma, maksimal 5.000 baris / 2 MB.
- Header wajib: `nama,sku,harga_jual,satuan`. Opsional: `barcode,kategori,
  harga_modal,stok,min_stok,is_bahan_baku`.
- Preview wajib sebelum commit: jumlah baris, valid, error, tabel 20 baris
  pertama, dan daftar error dengan nomor baris + alasan.
- Validasi per baris: nama tidak kosong; SKU unik di file dan DB; angka
  integer ≥ 0; satuan dikenal; barcode valid; kategori dibuat otomatis atau
  error (pilih: error, jangan auto-create).
- Commit hanya baris valid dalam 1 transaksi DB; ringkasan hasil disimpan
  dan dapat diunduh sebagai file error.
- Opsi "update jika SKU sudah ada" default MATI.

```csv
nama,sku,barcode,harga_jual,harga_modal,stok,satuan
Kopi Susu,KS-001,8991234567890,18000,7000,50,pcs
Croissant,CR-001,,22000,9000,20,pcs
```

## Aturan Bisnis

1. Simpan uang sebagai INTEGER; semua input pengguna divalidasi ke integer
   sebelum masuk DB.
2. Data yang sudah dipakai transaksi tidak boleh hilang dari laporan; gunakan
   nonaktif/soft delete.
3. Perubahan master data tidak boleh mengubah hasil transaksi lama.
4. Unique constraint ditegakkan di DB dan divalidasi di service (pesan user-friendly).
5. Import CSV bersifat parsial yang eksplisit: baris error tidak masuk, dan
   hasilnya dilaporkan.
6. Hapus permanen hanya untuk data yang belum pernah direferensikan.

## Contoh Kasus

**Kasus 1 — Hapus produk yang pernah terjual.**
Input: produk "Kopi Susu" punya 120 transaksi, owner menekan Hapus.
Output: dialog "Produk pernah terjual dan tidak bisa dihapus. Nonaktifkan saja?"
→ `is_active = 0`; transaksi dan laporan lama tetap menampilkan produk tersebut.

**Kasus 2 — Edit harga produk setelah transaksi.**
Input: transaksi kemarin menjual Kopi Susu Rp 18.000; hari ini harga diubah
menjadi Rp 20.000. Output: transaksi lama tetap Rp 18.000 (snapshot di 02);
item baru memakai Rp 20.000; perubahan harga tercatat di audit log; item yang
sudah ada di keranjang tidak ikut berubah.

## Acceptance Criteria

- [ ] Semua field di tabel memiliki validasi yang dapat diuji.
- [ ] SKU/barcode/username/telepon unik ditegakkan case-insensitive.
- [ ] Harga dan HPP tidak pernah bertipe float.
- [ ] Produk dengan riwayat tidak bisa dihapus permanen.
- [ ] Edit harga tidak mengubah transaksi lama maupun item di keranjang.
- [ ] Gambar produk maksimal 800×800 px dan terkompres.
- [ ] Import CSV menampilkan preview dan error per baris sebelum commit.
- [ ] Import CSV commit atomik untuk baris valid.
- [ ] Semua setting M1 tersedia dan divalidasi lewat service.
- [ ] Perubahan sensitif tercatat di audit log.

## Referensi

- 02-database.md, 03-auth-permissions-audit.md
- 05-inventory-purchasing.md, 06-sales-checkout.md
- 09-reports-dashboard.md, 10-settings.md
- 13-edge-cases.md, 14-milestones.md
