# 09 — Reports & Dashboard

## Tujuan

Menetapkan isi dashboard manager dan sepuluh laporan operasional OvaPOS,
termasuk definisi perhitungan yang wajib dipakai konsisten, filter global,
format export XLSX/PDF, target performa, dan opsi backup agregat ke backend.

## Ruang Lingkup

- Dibahas: dashboard, daftar laporan, metrik & rumus, filter, export,
  performa, sync agregat opsional.
- Tidak dibahas: UI detail layar, cara membangun query, laporan laba per item
  (M3 lanjutan), dashboard admin web (TBD di luar MVP).

## Spesifikasi

### Dashboard Manager

Akses: manager/owner (`report.sales`, `report.profit`). Kasir tidak melihat
dashboard manager.

Kartu ringkasan "Hari ini" (zona waktu toko):

| Kartu | Metrik | Rumus |
|---|---|---|
| Omzet | Penjualan neto | Σ (subtotal − diskon_transaksi) transaksi efektif |
| Transaksi | Jumlah transaksi | COUNT transaksi `paid`/`partial_refund` |
| Rata-rata | Rata-rata per transaksi | Total diterima ÷ jumlah transaksi |
| Item terjual | Total qty | Σ qty item − qty refund |
| Laba kotor | Omzet − HPP | HPP dari snapshot `transaction_items.harga_modal` |

Tambahan: grafik **7 hari** (bar) dan **30 hari** (line) untuk omzet/laba,
top 5 produk terlaris (qty + omzet), breakdown per metode bayar, breakdown per
sumber order, daftar stok kritis (05), status shift aktif, dan tombol cepat
(Transaksi Baru, Laporan Hari Ini, Tutup Shift, Export, Kelola Produk).

### Filter Global

Berlaku untuk semua laporan kecuali yang menyatakan lain:

| Filter | Pilihan | Default |
|---|---|---|
| Tanggal | Hari ini, 7 hari, 30 hari, bulan ini, custom | Hari ini |
| Kasir | Semua / satu kasir | Semua |
| Metode bayar | Semua / tunai / QRIS / transfer / kartu / online / piutang | Semua |
| Sumber order | Semua / Dine In / Take Away / marketplace / online / retail | Semua |
| Kategori | Semua / satu kategori (bila relevan) | Semua |

Rentang tanggal dihitung pada zona waktu toko (`store.timezone`), dari
00:00:00 sampai 23:59:59 lokal, lalu dikonversi ke UTC.

### Definisi Perhitungan (WAJIB Konsisten)

- **Omzet** = Σ (`subtotal` − `diskon_transaksi`) transaksi efektif.
  Sesudah diskon (item, transaksi, voucher, member), **sebelum** pajak,
  service charge, dan pembulatan. Service charge dan pajak BUKAN omzet.
- **Total diterima** = Σ `total` (termasuk pajak, service, pembulatan).
- **Transaksi efektif** = status `paid` atau `partial_refund`, bukan
  `void`, bukan arsip (`deleted_at`), dikurangi dampak refund.
- **HPP** = Σ (`harga_modal` snapshot × qty) − Σ (`harga_modal` snapshot
  × qty_refund × [terima_barang = true]). HPP hanya dikurangi bila barang fisik
  dikembalikan; bila barang tidak kembali (mis. makanan sudah dimakan), HPP
  tetap karena biaya sudah keluar. JANGAN memakai `products.harga_modal` saat ini.
- **Laba kotor** = Omzet − HPP. Margin = Laba kotor ÷ Omzet × 100.
- **Diskon** = Σ `diskon_item` + Σ `diskon_transaksi`.
- **Pajak** = Σ `transactions.pajak` (exclusive + nilai ekstraksi inclusive).
- **Item terjual** = Σ qty item − qty refund.
- **Refund** mengurangi omzet, item, dan total diterima proporsional; HPP hanya
  dikurangi bila `terima_barang = true` (stok juga hanya kembali bila true).
  Rujuk 07: aturan refund + `terima_barang`.
- Void dan arsip tidak masuk metrik mana pun kecuali dihitung terpisah.
- Sumber tabel: 02 (`transactions`, `transaction_items`, `diskon_detail`).

### Daftar Laporan

Setiap laporan dapat di-export XLSX dan PDF kecuali dinyatakan lain.

#### 1. Laporan Penjualan
- **Metrik**: omzet, total diterima, jumlah transaksi, item, diskon, pajak, service, refund, void.
- **Filter**: global; pengelompokan harian/mingguan/bulanan/custom.
- **Kolom**: periode, transaksi, item, omzet, diskon, pajak, service, total, refund.
- **Definisi**: agregasi transaksi efektif per periode; baris total di akhir.
- **Export**: sheet `Ringkasan`, `Detail Harian`.

#### 2. Laporan Laba
- **Metrik**: omzet, HPP (snapshot), laba kotor, margin %.
- **Filter**: global; per hari/periode.
- **Kolom**: periode, omzet, HPP, laba kotor, margin.
- **Definisi**: HPP memakai snapshot; refund mengurangi HPP.
- **Export**: sheet `Laba`.

#### 3. Produk Terlaris & Dead Stock
- **Metrik**: qty terjual, omzet, laba per produk.
- **Filter**: global, top N (10/20/50), periode dead stock (default 30 hari).
- **Kolom terlaris**: produk, varian, qty, omzet, laba.
- **Kolom dead stock**: produk, stok saat ini, nilai stok, terakhir terjual.
- **Definisi**: dead stock = qty terjual 0 dalam periode dan stok > 0.
- **Export**: sheet `Terlaris`, `Dead Stock`.

#### 4. Laporan Stok
- **Metrik**: valuasi stok (Σ stok × HPP), mutasi per tipe, stok kritis.
- **Filter**: tanggal mutasi, kategori, produk, tipe mutasi.
- **Kolom valuasi**: produk, stok, HPP, nilai.
- **Kolom mutasi**: waktu, produk, tipe, qty, saldo, referensi, user.
- **Definisi**: stok dari saldo mutasi (05); nilai memakai HPP saat ini untuk valuasi.
- **Export**: sheet `Valuasi`, `Mutasi`, `Kritis`.

#### 5. Laporan Pajak
- **Metrik**: dasar pengenaan, tarif, nominal per jenis pajak.
- **Filter**: periode, jenis pajak.
- **Kolom**: periode, jenis pajak, tarif, dasar, nominal.
- **Definisi**: Σ `transactions.pajak` per jenis; inclusive dipisah sebagai "sudah termasuk".
- **Export**: sheet `Rekap PPN`.

#### 6. Laporan Kas / Shift
- **Metrik**: kas awal, penjualan tunai, non-tunai, cash in, cash out, refund tunai, kas sistem, kas fisik, selisih.
- **Filter**: per shift, per periode, status shift.
- **Kolom**: shift, kasir, buka, tutup, kas awal, tunai, non-tunai, in, out, sistem, fisik, selisih.
- **Definisi**: sesuai 11; void tidak dihitung, refund tunai mengurangi.
- **Export**: sheet `Shift`, `Ringkasan`.

#### 7. Laporan per Kasir
- **Metrik**: transaksi, omzet, total, diskon, void, refund, rata-rata.
- **Filter**: global.
- **Kolom**: kasir, transaksi, omzet, total, diskon, void, refund, rata-rata.
- **Definisi**: transaksi efektif per `kasir_id`; void dihitung terpisah.
- **Export**: sheet `Kasir`.

#### 8. Laporan per Jam / Daypart (F&B)
- **Metrik**: transaksi, item, omzet per jam.
- **Filter**: global; daypart dapat dikonfigurasi (default Sarapan 06–10, Makan Siang 11–14, Makan Malam 17–21).
- **Kolom**: jam/daypart, transaksi, item, omzet.
- **Definisi**: jam memakai zona toko.
- **Export**: sheet `Per Jam`.

#### 9. Laporan per Kategori
- **Metrik**: qty, omzet, HPP, laba per kategori.
- **Filter**: global.
- **Kolom**: kategori, qty, omzet, laba, margin.
- **Definisi**: kategori diambil dari produk saat transaksi (snapshot kategori TBD bila kategori berubah).
- **Export**: sheet `Kategori`.

#### 10. Laporan Piutang Pelanggan
- **Metrik**: total piutang, jumlah pelanggan, umur piutang.
- **Filter**: pelanggan, status, jatuh tempo.
- **Kolom**: pelanggan, total piutang, transaksi terakhir, pembayaran terakhir, umur.
- **Definisi**: Σ sisa piutang transaksi metode `piutang` − pembayaran.
- **Export**: sheet `Piutang`.

### Export XLSX

- Satu file per laporan, multi-sheet sesuai daftar di atas.
- Baris header sebelum tabel: nama toko, periode, dicetak oleh, tanggal cetak, timezone.
- Format angka `#,##0` (integer Rupiah), tanggal `DD/MM/YYYY HH:mm`.
- Freeze pane pada header tabel; lebar kolom disesuaikan; baris total tebal.
- Nama file: `OvaPOS_{laporan}_{yyyyMMdd-HHmm}.xlsx`.

### Export PDF

- Header: logo toko + nama/alamat/telepon, judul laporan, periode, dicetak oleh.
- Tabel dengan kolom ringkas (A4 landscape untuk laporan lebar).
- Footer: nomor halaman `Hal. X dari Y`, tanda tangan manager (garis + nama).
- Nama file: `OvaPOS_{laporan}_{yyyyMMdd-HHmm}.pdf`.

### Performa

- Laporan 30 hari render < 2 detik pada 10.000 transaksi.
- Agregasi di SQL (GROUP BY, SUM, COUNT), bukan loop di Dart.
- Manfaatkan index 02 (`created_at`, `kasir_id`, `sumber_order`,
  `metode_bayar`, `product_id`).
- Pagination 50 baris untuk laporan detail; ringkasan dihitung di query terpisah.
- Export dijalankan di background dengan indikator progres dan dapat dibatalkan.
- Index mengikuti 02 (daftar index wajib).

### Backend Sync (Opsional)

| Method | Endpoint | Fungsi |
|---|---|---|
| POST | /api/v1/reports/daily-summaries | Push agregat harian (omzet, transaksi, laba) |
| GET | /api/v1/reports/daily-summaries | Tarik agregat untuk admin web |

Agregat dikirim manual/terjadwal saat online dengan `idempotency_key`
(`device_id:ringkasan:tanggal`). Backend hanya untuk dashboard admin web,
bukan sumber kebenaran laporan lokal. Untuk restore, rujuk 13 B1/B2.

## Aturan Bisnis

1. Semua laporan memakai definisi metrik di atas; tidak boleh ada rumus
   berbeda antar laporan.
2. HPP laporan memakai snapshot item, bukan harga modal terkini.
3. Void dan arsip tidak masuk omzet; refund mengurangi metrik terkait.
4. Pajak, service, dan pembulatan tidak masuk omzet.
5. Filter tanggal memakai zona toko lalu dikonversi ke UTC.
6. Angka di layar = angka di export untuk filter yang sama.
7. Export tidak boleh mengubah data.

## Contoh Kasus

**Kasus 1 — Laporan penjualan 1 hari.**
Input: 10 transaksi paid, 2 void, 1 refund sebagian Rp 20.000.
Output: omzet hanya dari 10 transaksi efektif dikurangi refund; void
ditampilkan di kolom terpisah; total diterima sesuai struk.

**Kasus 2 — Perubahan HPP produk.**
Input: HPP produk naik hari ini, laporan bulan lalu dibuka.
Output: laporan bulan lalu TIDAK berubah karena memakai snapshot
`harga_modal` di item.

**Kasus 3 — Filter custom lintas tengah malam.**
Input: 22/12 00:00–23/12 23:59 WITA.
Output: transaksi 22/12 23:30 WITA masuk tanggal 22, bukan 23, karena
rentang dihitung di zona toko.

**Kasus 4 — Refund tanpa barang kembali.**
Input: 1 Kopi Susu Rp 18.000 (HPP Rp 7.000) direfund, `terima_barang = false`.
Output: omzet dan total diterima berkurang; HPP TETAP Rp 7.000; stok tidak
bertambah; laba kotor turun sebesar omzet refund.

## Acceptance Criteria

- [ ] Dashboard menampilkan 5 kartu ringkasan, grafik 7/30 hari, top 5, metode, sumber, stok kritis.
- [ ] 10 laporan tersedia dengan filter global yang berfungsi.
- [ ] Omzet = sesudah diskon, sebelum pajak/service, konsisten di semua laporan.
- [ ] Laba memakai HPP snapshot, bukan master.
- [ ] Void/arsip tidak masuk omzet; refund mengurangi.
- [ ] Export XLSX multi-sheet dan PDF sesuai header/footer.
- [ ] Angka layar = angka export.
- [ ] Laporan 30 hari < 2 detik pada dataset referensi.
- [ ] Agregasi dilakukan di SQL.
- [ ] Filter tanggal memakai zona toko.

## Referensi

- 02-database.md, 05-inventory-purchasing.md, 06-sales-checkout.md
- 07-transactions.md, 10-settings.md, 11-shift-cash.md
- 13-edge-cases.md, 14-milestones.md
