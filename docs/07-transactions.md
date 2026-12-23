# 07 — Transaksi, Void & Refund

## Tujuan

Mendefinisikan pengelolaan transaksi yang sudah tersimpan: daftar, detail,
cetak ulang, kebijakan edit, hapus/arsip, void, refund, riwayat pelanggan, dan
status antrean cetak. Semua aksi yang mengubah uang atau stok wajib
terotorisasi dan tercatat.

## Ruang Lingkup

- Dibahas: status transaksi, list & filter, detail, cetak ulang, edit,
  hapus/arsip, void, refund, riwayat pelanggan, print queue, sync opsional.
- Tidak dibahas: checkout (06), format struk (08), laporan (09), shift (11),
  permission detail (03), skema (02).

## Spesifikasi

### Status Transaksi

| Status | Arti | Masuk omzet? | Stok |
|---|---|---|---|
| `draft` | Keranjang/bill belum dibayar | Tidak | Belum dipotong |
| `hold` | Diparkir | Tidak | Belum dipotong |
| `paid` | Lunas | Ya | Sudah dipotong |
| `void` | Dibatalkan setelah lunas | Tidak | Dikembalikan |
| `refund` | Direfund seluruhnya | Tidak (dikurangi) | Dikembalikan bila barang diterima |
| `partial_refund` | Direfund sebagian | Ya, sisa neto | Sesuai item refund |
| `deleted_at` terisi | Arsip (tersembunyi) | Tidak | Dikembalikan |

Status tidak boleh melompat: `paid` → `void` atau `paid` → `partial_refund`
→ `refund`. `void` tidak dapat di-undo.

### List Transaksi

Kolom: waktu (lokal), nomor struk, kasir, sumber order, metode bayar, total,
status, aksi (cetak ulang).

| Filter | Pilihan |
|---|---|
| Tanggal | Hari ini, 7 hari, 30 hari, custom (rentang, zona toko) |
| Kasir | Semua / per kasir |
| Metode | Semua, tunai, QRIS, transfer, kartu, online, piutang |
| Sumber | Semua, Dine In, Take Away, GoFood, GrabFood, ShopeeFood, Online, Retail |
| Status | Semua, paid, void, refund, partial_refund, hold, arsip |

Pencarian: nomor struk, nama pelanggan. Urutan default terbaru; pagination 50
baris; ringkasan atas: jumlah transaksi, total paid, total refund, jumlah void.
Kasir hanya melihat transaksi miliknya (03).

### Detail Transaksi

Menampilkan: nomor, waktu lokal + zona, kasir, approver (bila ada), sumber,
meja/pelanggan, item (nama, varian, modifier, qty, harga, subtotal), diskon
per komponen, pajak, service, pembulatan, total, semua payment + kembalian,
status, dan audit mini (created/edited/void/refund oleh siapa).

### Cetak Ulang Struk

- Tersedia dari detail dan list; TIDAK mengubah data.
- Format sama dengan struk asli; bila transaksi pernah diedit metadata,
  struk memakai data terkini dan menandai "cetak ulang".
- Setiap cetak ulang masuk `print_jobs`, bukan transaksi baru.

### Kebijakan Edit

| Field | Boleh diedit? | Syarat |
|---|---|---|
| catatan transaksi | Ya | Manager + PIN, audit |
| pelanggan | Ya | Manager + PIN, audit |
| meja | Ya | Manager + PIN, audit; hanya bila meja baru kosong |
| sumber order | Tidak | Koreksi via void + baru |
| item, qty, modifier, harga | Tidak | Void + transaksi baru / refund |
| diskon, pajak, total | Tidak | Void + transaksi baru / refund |
| payments | Tidak | Koreksi via refund atau void + transaksi baru |

Aturan: total final TIDAK boleh diedit langsung. Koreksi uang hanya melalui
alur resmi:

1. Shift masih aktif dan transaksi belum direfund → **void** lalu buat
   transaksi baru.
2. Shift sudah tutup atau pelanggan mengembalikan barang → **refund**
   (penuh/sebagian), lalu buat transaksi baru bila perlu.

Setiap edit metadata menyimpan `data_sebelum`/`data_sesudah` di audit log.
Catatan: skenario 13 (T4) diselesaikan dengan aturan ini; sistem menolak edit
item dan menawarkan void + transaksi baru.

### Hapus / Arsip

- Hanya manager/owner + PIN + alasan wajib.
- Hanya untuk transaksi salah input/duplikat/test, BUKAN untuk retur
  pelanggan (pakai refund). Rujuk 13 T5.
- Efek: `deleted_at` diisi, status `void`, stok dikembalikan, tidak tampil di
  list/laporan default (tampil hanya dengan filter "arsip").
- Hanya selama shift masih aktif. Setelah shift tertutup, gunakan refund.
- Baris, item, dan payment TIDAK dihapus permanen.

**Void** = transaksi dibatalkan, `status = 'void'`, tetap tampil di daftar
void & laporan sebagai void. **Arsip** = aksi terpisah di atas transaksi
void, set `deleted_at`, sembunyi dari daftar void default; hanya manager,
dengan alasan.

### Void

Syarat: status `paid`, belum pernah refund, shift aktif, transaksi milik shift
aktif, permission `transaction.void` (PIN manager).

Langkah: PIN + alasan → konfirmasi ringkasan (total, item) → dalam 1 transaksi
DB: status `void`, mutasi stok kebalikan (+ produk jadi, + bahan baku BOM),
print job "struk void" (opsional), audit log.

Dampak laporan: transaksi void tidak masuk omzet, tetapi tampil terpisah
dengan badge dan alasan. Kas tunai void otomatis mengurangi kas shift.
Tidak dapat di-undo; jika ingin menjual lagi, buat transaksi baru.

### Refund

Syarat: status `paid` atau `partial_refund`, belum `void`, permission
`transaction.refund`.

Parameter: penuh/sebagian, item + qty, metode refund (default metode asli:
tunai/QRIS/transfer), `terima_barang` (default true untuk barang fisik),
alasan wajib. Setiap refund item wajib `terima_barang` (boolean): true → stok
kembali, HPP dikurangi; false → stok tetap, HPP tetap. Bila item dalam satu
refund memiliki flag berbeda, buat refund terpisah per flag. Kejadian refund
disimpan di tabel `refunds` (02) beserta detail item.

Perhitungan refund (integer):

1. `nilai_item_i = Σ(harga_jual × qty_refund − porsi diskon_item)`.
2. Alokasi diskon transaksi + voucher + member proporsional:
   `alokasi_i = round_half_up(diskon_total × nilai_item_i / A)`; sisa
   pembulatan dibebankan ke item terakhir.
3. Nilai setelah diskon `ND_i = nilai_item_i − alokasi_i`.
4. Pajak & service proporsional:
   `refund_i = ND_i + round_half_up(pajak × ND_i / D) + round_half_up(service × ND_i / D)`.
5. Refund penuh = total yang dibayar (termasuk pembulatan).
6. Partial refund tidak mengembalikan pembulatan `R`.

Efek stok: bila `terima_barang = true`, mutasi `retur_pelanggan` (+qty) dan
bahan baku dikembalikan sesuai resep; bila false, stok tidak berubah
(barang rusak/tidak kembali).

Payment refund dicatat sebagai baris `payments` baru dengan `status =
refund`, `jumlah` positif, `referensi` = nomor refund. Status transaksi:
`refund` bila semua qty direfund, selain itu `partial_refund`. Struk refund
memakai nomor asal + `-R1`, `-R2`.

Refund tidak boleh melebihi total yang sudah dibayar − refund sebelumnya.
Qty refund ≤ qty terjual − qty_refund (rujuk 13 ST3).
Transaksi dari shift yang sudah ditutup tidak dapat di-void; koreksi hanya
via refund (persetujuan manager) + transaksi baru.
Refund tunai mengurangi kas shift aktif.

### Perbandingan Aksi

| Aspek | Void | Refund | Hapus/Arsip |
|---|---|---|---|
| Tujuan | Batalkan transaksi salah | Uang/barang kembali | Sembunyikan salah input |
| Stok | Kembali penuh | Kembali bila terima_barang | Dikembalikan |
| Uang | Tidak ada refund | Dikembalikan sesuai hitung | Tidak ada refund |
| Laporan | Dikeluarkan | Neto | Dikeluarkan |
| Bisa di-undo | Tidak | Tidak (refund berikutnya) | Tidak |
| Batas waktu | Shift aktif | Kapan saja | Shift aktif |
| Audit | Wajib | Wajib | Wajib |

### Riwayat per Pelanggan

Dari detail transaksi atau halaman pelanggan: daftar transaksi pelanggan
(waktu, nomor, total, status), total belanja, poin, piutang. Sumber data sama
dengan list transaksi (tidak ada duplikasi).

### Print Queue

- Setiap transaksi menampilkan status cetak: `tercetak`, `antre`, `gagal`.
- Aksi per baris: "Cetak Ulang", "Lewati".
- Antrean maksimal 5 (FIFO), detail state di 08.
- Transaksi tetap valid meskipun struk gagal dicetak.

### Backend Sync (Opsional)

| Method | Endpoint | Fungsi |
|---|---|---|
| POST | /api/v1/transactions/batch | Push transaksi (idempotent per id) |
| GET | /api/v1/transactions?since= | Tarik perubahan (opsional) |
| GET | /api/v1/transactions/{id} | Detail verifikasi |

Hanya berjalan online dan manual; backend bukan sumber kebenaran transaksi.

## Aturan Bisnis

1. Transaksi `paid` tidak pernah dihapus permanen.
2. Setiap void/refund/hapus/edit wajib alasan, PIN, dan audit log dalam
   transaksi DB yang sama dengan perubahan data.
3. Stok tidak boleh dikembalikan dua kali (void setelah refund ditolak).
4. Total refund tidak boleh melebihi nilai yang dibayar dan dikembalikan.
5. Laporan historis shift tertutup tidak boleh berubah akibat void/hapus;
   gunakan refund.
6. Struk ulang tidak membuat transaksi/payment baru.
7. Semua angka refund dihitung integer dan disimpan.

## Contoh Kasus

**Kasus 1 — Void transaksi terakhir.**
Input: transaksi Rp 58.000 (tunai) baru saja selesai; manager menekan Void
dengan alasan "salah pelanggan". Output: status `void`, stok +, kas shift
−58.000, audit log berisi pelaku, approver, alasan; struk asli tetap ada
dengan badge VOID.

**Kasus 2 — Refund sebagian 1 Croissant.**
Input: dari transaksi (a) di 06 (A 58.000, member 5.800, PPN 5.742, total
58.000) refund 1 Croissant Rp 22.000, barang diterima kembali.
Output:
`alokasi = round_half_up(5.800 × 22.000 / 58.000) = 2.200`;
`ND = 19.800`; `PPN = round_half_up(5.742 × 19.800 / 52.200) = 2.178`;
refund = 21.978; stok Croissant +1; status `partial_refund`; struk refund
`TRX-…-R1`.

**Kasus 3 — Refund tanpa barang kembali.**
Input: pelanggan membatalkan Kopi Susu yang sudah dibuat, `terima_barang =
false`. Output: uang dikembalikan, stok TIDAK bertambah, alasan wajib, audit.

## Acceptance Criteria

- [ ] Filter tanggal/kasir/metode/sumber/status dan pencarian berfungsi.
- [ ] Kasir hanya melihat transaksi miliknya; manager melihat semua.
- [ ] Edit hanya untuk metadata; item/uang/payment ditolak dengan arahan.
- [ ] Void mengembalikan stok + BOM dan mengurangi kas shift.
- [ ] Void setelah refund ditolak.
- [ ] Refund penuh/sebagian menghitung alokasi diskon & pajak sesuai rumus.
- [ ] Refund `terima_barang = false` tidak mengubah stok.
- [ ] Hapus/arsip hanya soft delete dan tidak tampil di laporan default.
- [ ] Cetak ulang tidak mengubah data.
- [ ] Semua aksi sensitif tercatat di audit log dengan before/after.
- [ ] Status print queue tampil dan bisa dicetak ulang/dilewati.

## Referensi

- 02-database.md, 03-auth-permissions-audit.md
- 05-inventory-purchasing.md, 06-sales-checkout.md
- 08-printing.md, 09-reports-dashboard.md, 11-shift-cash.md
- 13-edge-cases.md, 14-milestones.md
