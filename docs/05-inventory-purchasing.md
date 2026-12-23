# 05 — Inventory & Purchasing

## Tujuan

Menetapkan aturan mutasi stok, opname, bahan baku (BOM), satuan ganda,
purchase order, HPP, utang supplier, dan retur. Semua proses stok harus
menghasilkan jejak yang dapat diaudit dan saldo yang konsisten.

## Ruang Lingkup

- Dibahas: jenis mutasi, opname, penyesuaian, low stock, BOM, konversi
  satuan, PO, update HPP, utang supplier, retur supplier, sync opsional.
- Tidak dibahas: checkout & pembayaran (06), void/refund transaksi (07),
  laporan stok lengkap (09), skema tabel (02), permission detail (03).
- Semua kuantitas `integer` pada satuan terkecil; semua uang `integer` Rupiah.

## Spesifikasi

### Prinsip Stok

1. `stock_movements` adalah **sumber kebenaran** saldo stok; kolom saldo
   (jika ada cache) hanya hasil rekonsiliasi.
2. Satu operasi stok = satu transaksi DB: mutasi + update saldo + audit
   (bila perlu) commit bersama atau rollback bersama.
3. Mutasi bersifat append-only: koreksi dibuat dengan mutasi baru, bukan
   mengubah baris lama.
4. Stok tidak boleh minus, kecuali `stock.allow_negative = true` atau opname
   yang disetujui manager.
5. Harga modal (HPP) selalu `integer ≥ 0`.

### Mutasi Stok

| Tipe | Arah qty | Pemicu | Referensi |
|---|---|---|---|
| `penjualan` | − | Checkout transaksi | transaction_id |
| `pembelian` | + | Terima barang PO | purchase_order_item_id |
| `opname` | ± | Simpan sesi opname | opname_session_id |
| `penyesuaian` | ± | Koreksi manual | alasan + user |
| `retur_pelanggan` | + | Refund/retur pelanggan | transaction_id |
| `retur_supplier` | − | Retur ke supplier | purchase_order_id |
| `void` | + | Void transaksi (kebalikan penjualan) | transaction_id |
| `bahan_baku_terpakai` | − | BOM saat produk jadi terjual | transaction_id |

Field mutasi: `id` (UUID), `product_id`, `variant_id` (nullable), `tipe`,
`qty` (bertanda), `qty_sebelum`, `qty_sesudah`, `referensi_tipe`,
`referensi_id`, `user_id`, `catatan`, `created_at` UTC. Invariant:
`qty_sesudah = qty_sebelum + qty` dan `qty_sesudah ≥ 0` (kecuali diizinkan).

Siapa yang memicu: kasir (penjualan, retur pelanggan), manager (opname,
penyesuaian, retur supplier, PO), sistem (BOM, void mengikuti hak akses 03).

### Stok Opname

Alur:

1. Manager memilih cakupan (semua produk / kategori / daftar produk) →
   sesi `draft` dibuat dengan snapshot stok sistem.
2. Kasir/manager memasukkan qty fisik per produk (boleh disimpan sementara).
3. Sistem menghitung `selisih = fisik − sistem` dan nilai Rupiah
   (`selisih × HPP`).
4. Setiap baris berselisih WAJIB memiliki alasan (rusak/hilang/expired/
   koreksi/lainnya + catatan).
5. Review: total item dihitung, total selisih +/-.
6. Bila total nilai selisih melebihi threshold (default Rp 100.000 atau 10%),
   wajib PIN manager.
7. Simpan: mutasi `opname` dibuat per baris, saldo diperbarui, status
   `selesai`, laporan selisih dapat dicetak/di-export.

Status sesi: `draft` → `dihitung` → `menunggu_persetujuan` → `selesai` /
`dibatalkan`. Opname tidak mengubah harga produk. Bila ada penjualan selama
sesi, sistem menampilkan peringatan dan menghitung ulang selisih terhadap
stok saat simpan.

### Penyesuaian Stok Manual

- Alasan wajib: `rusak`, `hilang`, `expired`, `koreksi`.
- Field: produk/varian, qty bertanda, alasan, catatan (wajib untuk `koreksi`).
- Approval PIN manager wajib bila nilai selisih > `stock.adjust_threshold`
  (default Rp 100.000) atau qty > 10 unit.
- Setiap penyesuaian tercatat di audit log (03).

### Low Stock Alert

- Kondisi: produk aktif, `track_stock = 1`, `stok ≤ min_stok`.
- Tampilan: badge dashboard ("3 produk stok menipis"), daftar dengan status
  `habis` (stok ≤ 0) dan `menipis`.
- Notifikasi lokal maksimal 1×/hari per produk; tidak dikirim untuk produk
  nonaktif atau `track_stock = 0`.

### BOM / Resep (F&B)

- Resep: produk jadi (atau varian) → daftar bahan baku + qty (satuan terkecil).
- Bahan baku adalah produk dengan `is_bahan_baku = 1`; bahan baku TIDAK boleh
  memiliki resep sendiri (maksimal 1 level di MVP).
- Resep varian menimpa resep dasar produk.
- Saat produk jadi terjual: dalam transaksi checkout yang sama, buat mutasi
  `bahan_baku_terpakai` untuk setiap bahan (`qty_resep × qty_jual`).
- Bahan baku tidak cukup:
  - `bom.insufficient_policy = tolak` (default): checkout ditolak dengan pesan
    "Bahan habis: Susu (butuh 200 ml, sisa 50 ml)."
  - `peringatan`: kasir mendapat konfirmasi "Stok bahan akan minus. Lanjutkan?"
    dan hasilnya dicatat di audit log.
- HPP produk jadi dapat dihitung otomatis dari resep (setting), tetap disimpan
  sebagai integer di `harga_modal`.

### Satuan Ganda

- Stok SELALU disimpan dalam satuan terkecil: gram (kg), ml (liter), pcs.
- Konversi: `1 kg = 1000 gram`, `1 liter = 1000 ml`, `1 pcs = 1`.
- Input kasir desimal maksimal 3 angka: `1,250 kg` → disimpan `1250` gram.
  JANGAN menyimpan `1.25` sebagai REAL.
- Harga jual diinput per satuan jual (contoh Rp 60.000/kg). Subtotal baris:
  `round_half_up(harga_jual × qty_satuan_terkecil / faktor)`.
- Pembulatan per baris; selisih pembulatan dicatat pada kolom `pembulatan`
  transaksi agar total konsisten.
- Contoh: Rp 60.000/kg × 0,250 kg = Rp 15.000 (15000 × 250 / 1000).

### Purchase Order

State: `draft` → `dikirim` → `sebagian` → `selesai`; `draft`, `dikirim`,
atau `sebagian` dapat menjadi `batal`. Status `selesai` final.

| Field header | Aturan |
|---|---|
| nomor | Otomatis `PO-YYYYMMDD-NNN`, unik |
| supplier_id | Supplier aktif |
| tanggal | UTC, tidak boleh masa depan > 1 hari |
| status | Sesuai state di atas |
| total | Σ subtotal item, integer |
| catatan | Maks 500 |
| user_id | Pembuat |

| Field item | Aturan |
|---|---|
| product_id / variant_id | Produk aktif |
| qty_dipesan | Integer > 0 |
| qty_diterima | 0 ≤ nilai ≤ qty_dipesan |
| harga_beli | Integer ≥ 0 |
| subtotal | qty_diterima (saat terima) × harga_beli |

Validasi: minimal 1 item; produk unik per PO (gabungkan qty); tidak boleh
menerima lebih dari sisa; PO selesai hanya bila semua item diterima penuh
atau manager mengonfirmasi penutupan dengan sisa.

Aksi terima barang: input qty diterima per item → konfirmasi → mutasi
`pembelian` + update saldo + update HPP (bawah) + status PO, semuanya dalam
satu transaksi DB.

### Update HPP

Metode dipilih di setting `purchase.hpp_method` (default `last_cost`):

| Metode | Rumus / aturan |
|---|---|
| `last_cost` | HPP baru = harga_beli pada penerimaan terakhir |
| `weighted_average` | `HPP_baru = round_half_up((stok_lama × HPP_lama + qty × harga_beli) / (stok_lama + qty))` |

Bila stok lama = 0, HPP = harga_beli. HPP per varian dihitung terpisah bila
varian memiliki harga modal sendiri. HPP tidak boleh negatif.

### Utang Supplier

Field tagihan: `purchase_order_id`, `supplier_id`, `jumlah_tagihan`,
`jumlah_dibayar`, `sisa`, `jatuh_tempo`, `status` (`belum_lunas`,
`sebagian`, `lunas`), `catatan`, timestamps.

Pembayaran utang: jumlah > 0 dan ≤ sisa, metode (`tunai`, `transfer`),
catatan, user, waktu. Setelah bayar: `sisa` dan `status` diperbarui + audit
log. Laporan utang per supplier menampilkan total sisa dan aging
(0–30, 31–60, > 60 hari).

### Retur ke Supplier

1. Manager memilih PO yang sudah diterima.
2. Pilih item dan qty retur (≤ `qty_diterima − qty_diretur`), alasan wajib.
3. Bila nilai retur > threshold, wajib PIN manager/owner.
4. Simpan: mutasi `retur_supplier` (−), nomor retur `RS-YYYYMMDD-NNN`.
5. Utang supplier berkurang bila tagihan belum dibayar; bila sudah dibayar,
   catat sebagai saldo kredit supplier.
6. Dampak HPP: metode `weighted_average` → hitung ulang setelah retur;
   `last_cost` → HPP tidak berubah kecuali stok menjadi 0 (HPP = 0).

### Backend Sync (Opsional, Manual)

| Method | Endpoint | Auth | Fungsi |
|---|---|---|---|
| POST | /api/v1/stock-movements/batch | Device token | Backup mutasi (idempotent per id) |
| GET | /api/v1/products | Device token | Ambil master produk cloud |
| GET | /api/v1/purchase-orders | Device token | Ambil PO cloud |
| POST | /api/v1/backups | Device token | Metadata backup |

Backend bukan sumber kebenaran stok; sync bersifat push (default) dan hanya
berjalan saat online. Setiap batch menyertakan `idempotency_key` (02) agar
pengiriman ulang tidak menggandakan mutasi.

## Aturan Bisnis

1. Semua qty stok integer; konversi desimal dilakukan di input, bukan di DB.
2. Tidak ada update/delete pada `stock_movements`.
3. Saldo stok setelah setiap operasi harus cocok dengan jumlah mutasi.
4. Opname dan penyesuaian manual wajib alasan; selisih besar wajib approval.
5. PO tidak boleh menerima melebihi qty dipesan.
6. HPP selalu integer ≥ 0 dan diperbarui hanya oleh pembelian/retur yang sah.
7. Bahan baku terpakai tercatat sebagai mutasi, bukan pengurangan diam-diam.
8. Semua aksi PO, opname, penyesuaian, retur, dan utang masuk audit log.

## Contoh Kasus

**Kasus 1 — Penjualan F&B memotong BOM.**
Input: jual 2× "Kopi Susu"; resep 200 ml susu + 15 g kopi.
Output: mutasi `penjualan` −2 (produk jadi), `bahan_baku_terpakai` −400 ml
susu, −30 g kopi. Bila susu sisa 300 ml dan policy `tolak`: checkout ditolak
dengan pesan bahan kurang.

**Kasus 2 — Terima PO dan update HPP.**
Input: stok 5 pcs, HPP Rp 8.000; terima 10 pcs × Rp 10.000.
Output: `last_cost` → HPP Rp 10.000; `weighted_average` →
(40.000 + 100.000) / 15 = Rp 9.333 (dibulatkan). Stok menjadi 15 pcs dan
mutasi `pembelian` +10 tercatat.

**Kasus 3 — Opname dengan selisih.**
Input: sistem 10 pcs, fisik 8 pcs, HPP Rp 5.000.
Output: selisih −2 pcs = −Rp 10.000, alasan "rusak" wajib; bila di atas
threshold, minta PIN manager; setelah simpan, stok 8 dan mutasi `opname` −2.

## Acceptance Criteria

- [ ] Semua mutasi tercatat dengan `qty_sebelum` dan `qty_sesudah` konsisten.
- [ ] Tidak ada jalur update/delete mutasi stok.
- [ ] Checkout produk jadi dengan BOM memotong bahan dalam transaksi yang sama.
- [ ] Bahan kurang ditolak (default) atau dikonfirmasi sesuai setting.
- [ ] Input 1,250 kg tersimpan sebagai 1250 gram (integer), bukan 1.25.
- [ ] PO mengikuti state machine dan menerima qty parsial.
- [ ] HPP diperbarui sesuai metode setting dan tidak pernah negatif.
- [ ] Utang supplier berkurang setelah pembayaran/retur dan tercatat audit.
- [ ] Opname dan penyesuaian manual wajib alasan; selisih besar wajib PIN.
- [ ] Low stock alert muncul untuk stok ≤ min_stok maksimal 1×/hari.

## Referensi

- 02-database.md, 03-auth-permissions-audit.md, 04-master-data.md
- 06-sales-checkout.md, 07-transactions.md
- 09-reports-dashboard.md, 13-edge-cases.md, 14-milestones.md
