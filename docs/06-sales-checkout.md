# 06 — Penjualan & Checkout

## Tujuan

Mendefinisikan alur penjualan dari katalog sampai struk, termasuk keranjang,
sumber order, meja, pembayaran, split payment/bill, diskon, pajak, pembulatan,
hold order, dan checkout atomik. Dokumen ini adalah inti OvaPOS; kesalahan di
sini berarti kesalahan uang.

## Ruang Lingkup

- Dibahas: alur layar landscape, aturan keranjang, perhitungan diskon/pajak/
  pembulatan, split payment & split bill, hold, void terakhir, snapshot,
  atomic checkout, target performa, contoh perhitungan.
- Tidak dibahas: void/refund/edit setelah transaksi tersimpan (07), format
  struk (08), laporan (09), stok/BOM detail (05), auth (03).

## Spesifikasi

### Istilah & Notasi

| Notasi | Arti |
|---|---|
| A | Σ subtotal item = Σ((harga_jual + modifier) × qty − diskon_item) |
| B | A − diskon transaksi manual |
| C | B − voucher |
| D | C − diskon member tier |
| S | Service charge = round_half_up(D × persen / 10000) |
| P | Total pajak (exclusive yang ditambahkan; inclusive hanya informasi) |
| R | Pembulatan |
| Total | D + S + P + R (exclusive) atau D + S + R (inclusive) |

Semua nilai `integer` Rupiah. `round_half_up` = pembulatan ke integer terdekat,
.5 ke atas.

### Alur Layar (Landscape)

| # | Layar | Elemen utama | Aksi | Target |
|---|---|---|---|---|
| 1 | Katalog | Search, tab kategori, grid/list, favorit, badge stok | Tap produk / scan | Render < 300 ms; tambah < 100 ms |
| 2 | Keranjang | Panel kanan: item, qty, catatan, diskon, subtotal | Ubah qty, hapus, bayar, hold | Update < 100 ms |
| 3 | Pembayaran | Total besar, metode, input nominal, split, pelanggan | Pilih metode, checkout | Checkout < 1 detik |
| 4 | Selesai/Struk | Preview struk, status cetak | Cetak, share, transaksi baru | Kembali bersih < 500 ms |
| 5 | Bersih | Keranjang kosong, fokus search, shift tetap aktif | Mulai transaksi baru | < 500 ms |

Layout default landscape: 60% katalog (kiri), 40% keranjang (kanan);
pembayaran dibuka sebagai panel penuh di atas keranjang. Tablet 7" memakai
mode list ringkas, 10" memakai grid 4–6 kolom.

### Katalog

- Toggle grid/list; pencarian nama/SKU/barcode (debounce 250 ms).
- Tab kategori (horizontal scroll) + "Semua" dan "Favorit".
- Tombol cepat favorit: maksimal 12 produk, urut manual di setting.
- Indikator stok: hijau (> min), kuning (≤ min), merah (habis). Produk
  nonaktif tidak tampil.
- Tap produk tanpa varian/modifier langsung menambah qty +1 (merge).
- Tap produk dengan varian/modifier membuka bottom sheet.

### Tambah ke Keranjang

- **Varian**: wajib pilih satu (radio); stok per varian ditampilkan.
- **Modifier**: per grup sesuai `min_pilih`/`max_pilih`; harga tambahan
  dijumlahkan ke harga item.
- **Qty & catatan**: qty default 1; catatan item maksimal 100 karakter.
- **Scan barcode**: kamera (`mobile_scanner`) atau scanner Bluetooth
  (mode keyboard wedge). Barcode ditemukan → tambah; tidak ditemukan →
  "Barcode tidak dikenali: <kode>." + opsi cari manual.
- **Shortcut manual**: ketik SKU/barcode + Enter di kolom search.
- Validasi stok dilakukan saat tambah (peringatan/blokir sesuai setting) dan
  diulang final saat checkout. Rujuk 13 ST1 untuk stok 0.

### Keranjang

| Aksi | Aturan |
|---|---|
| Edit qty | Input numerik; qty 0 = hapus setelah konfirmasi |
| Hapus item | Konfirmasi bila qty > 1 |
| Edit harga | Manager/owner + PIN; harga ≥ 0; alasan wajib; audit; `harga_modal` tidak berubah |
| Catatan per item | Maks 100 karakter |
| Catatan pesanan | Maks 200 karakter |
| Merge item | Otomatis bila produk, varian, modifier, dan harga identik (dapat dimatikan) |
| Diskon | Level transaksi (manual), voucher, member (urutan di bawah) |

### Konfirmasi Pesanan (F&B)

Untuk F&B, kitchen ticket di-enqueue saat kasir menekan "Konfirmasi Pesanan"
(sebelum bayar). Struk pelanggan di-enqueue saat bayar sukses.
Untuk retail, tidak ada konfirmasi pesanan; struk di-enqueue saat bayar sukses.

### Sumber Order

| Pilihan UI | tipe_order | sumber_order | Default |
|---|---|---|---|
| Dine In | dine_in | pos | F&B |
| Take Away | take_away | pos | — |
| Retail (label Take Away di toko retail) | retail | pos | Retail |
| GoFood | delivery | gofood | — |
| GrabFood | delivery | grabfood | — |
| ShopeeFood | delivery | shopeefood | — |
| Online (web/WA) | delivery | online | — |

Default mengikuti tipe toko di setting: **Dine In** untuk F&B, **Retail**
untuk non-F&B. Order marketplace masuk sebagai `paid` oleh platform (metode
`online`), kasir hanya mengonfirmasi.

### Meja (F&B)

- Wajib untuk `dine_in` (rujuk 13 T3); pilihan grid meja dengan status + input nomor manual
  bila meja tidak terdaftar (`meja.manual = true`, disimpan di `catatan`).
- **Merge table**: gabungkan ≥ 2 meja ke satu transaksi; semua meja `terisi`;
  saat selesai semua kembali `kosong`.
- **Pindah meja**: meja asal `kosong`, tujuan `terisi`; boleh selama bill
  belum dibayar; dicatat di audit ringan.
- Meja `terisi` tidak bisa dipakai transaksi lain kecuali merge.

### Metode Pembayaran

| Metode | Input | Validasi | Status |
|---|---|---|---|
| Tunai | Nominal, tombol cepat (uang pas, 50rb, 100rb) | ≥ sisa; kembalian = bayar − total | `sukses` |
| QRIS statis | Tampilkan gambar QR toko | Kasir konfirmasi "dana sudah masuk" | `sukses` (manual) |
| QRIS dinamis | QR dari backend (online) | Status dari backend; timeout → `pending` | `pending`/`sukses`/`gagal` |
| Transfer Bank | Info rekening, nominal | Konfirmasi manual + bukti opsional | `sukses` (manual) |
| Kartu | Nomor approval EDC | Manual, tidak terintegrasi | `sukses` |
| Online | Order marketplace | Platform sudah dibayar | `sukses` |
| Piutang | Pelanggan terdaftar | Sisa piutang bertambah | `sukses` |

QRIS dinamis hanya aktif bila ada koneksi; offline otomatis menawarkan QRIS
statis (13, Q3).

### Split Payment

- Maksimal 3 baris pembayaran; setiap baris metode + nominal.
- Kolom "Sisa" otomatis = total − Σ pembayaran; tombol "Isi Sisa".
- Validasi: Σ pembayaran ≥ total; pembayaran non-tunai tidak boleh melebihi
  sisa; hanya pembayaran tunai yang boleh menghasilkan kembalian; kembalian
  dihitung sekali di akhir.
- Semua baris disimpan di `payments`; struk menampilkan seluruh pembayaran.

### Diskon

Urutan WAJIB (setiap langkah dihitung dari sisa, bukan dari subtotal awal):

1. **Diskon item** → A (tersimpan per baris di `diskon_item`).
2. **Diskon transaksi manual** → B = A − diskon (persen/nominal).
3. **Voucher** → C = B − nilai voucher.
4. **Member tier** → D = C − (C × tier%). Member selalu terakhir.

Aturan anti-ganda:

- Setiap komponen hanya dihitung sekali; base selalu hasil langkah sebelumnya.
- Diskon di-cap agar base tidak negatif; sisa diskon yang tidak terpakai
  dibuang dan dicatat.
- Pajak dihitung dari D (+ S), bukan dari A.
- Kasus total 0 (13 T1), diskon > total (13 D3), voucher (13 D1/D2).
- Rincian komponen diskon disimpan (JSON `diskon_detail`, lihat catatan
  skema) dan ditampilkan di struk.

### Pajak & Service Charge

- `S` dihitung dari D bila service charge aktif.
- **Exclusive**: P = Σ round_half_up((D + S) × persen_i / 10000) untuk setiap
  pajak exclusive; pajak tidak saling majemuk (compound).
- **Inclusive**: nilai pajak diekstrak `(D + S) × p / (100 + p)` sebagai
  informasi; TIDAK menambah total. Bila ada campuran, pajak exclusive tetap
  dihitung dari (D + S).
- Multi-pajak (contoh PPN 11% + pajak daerah 10%) dijumlahkan dari base yang
  sama, urutan `taxes.urutan` hanya memengaruhi tampilan.
- Service charge dikenai PPN karena bagian dari nilai jasa.

### Pembulatan

Setting `pembulatan.mode`: `none` (default), `up_100`, `down_100`,
`nearest_100`. Diterapkan paling akhir pada total.

| Mode | Total sebelum | Hasil | R |
|---|---|---|---|
| none | 57.942 | 57.942 | 0 |
| up_100 | 57.942 | 58.000 | +58 |
| down_100 | 57.942 | 57.900 | −42 |
| nearest_100 | 57.942 | 57.900 | −42 |

`R` disimpan di kolom `pembulatan`; total final = total sebelum + R.

### Split Bill

- Dimulai dari keranjang aktif sebelum pembayaran ("Pisah Bill").
- Mode **per item**: pindahkan item ke bill A/B/C. Mode **per orang**: tentukan
  jumlah orang, item dibagi otomatis dan dapat dipindah.
- Setiap bill menjadi transaksi turunan dengan `bill_group_id` yang sama,
  nomor induk + suffix (`-1`, `-2`), item subset.
- Diskon, pajak, dan service dialokasikan proporsional terhadap subtotal bill
  (sisa pembulatan ke bill terakhir).
- State per bill: `draft` (boleh diubah) atau `paid` (terkunci). Grup selesai
  saat semua bill `paid`.
- Bill `draft` dapat dibatalkan; bill `paid` hanya dikoreksi via refund (07).
- `bill_group_id` adalah ekstensi skema (lihat catatan skema di bawah).

### Hold / Park Order

- Simpan keranjang + meja + sumber order + pelanggan + kasir pemilik sebagai
  transaksi `hold`.
- Daftar held orders: nomor, waktu, total, meja, kasir; dapat di-resume.
- Resume hanya bila shift aktif; bila meja sudah dipakai, minta pilih meja
  baru.
- TTL default 24 jam (`hold.ttl_jam`, 1–72). Setelah TTL tampil "kedaluwarsa"
  dan perlu konfirmasi; data TIDAK dihapus otomatis.

### Void Transaksi Terakhir

- Hanya transaksi terakhir yang sudah `paid` pada shift aktif.
- Butuh PIN manager + alasan; menjalankan logika void di 07.
- Tidak dapat di-undo; transaksi tetap tersimpan dengan status `void`.

### Snapshot Harga

Saat item ditambahkan: simpan `nama_snapshot`, `sku_snapshot`,
`variant_nama_snapshot` (null bila tanpa varian), `harga_jual`
(setelah modifier), `harga_modal`, dan modifier ke baris item. Perubahan harga
produk, HPP, atau modifier setelahnya TIDAK mengubah item/transaksi tersebut.
Edit harga di keranjang hanya oleh manager dan tercatat audit.

### Atomic Checkout

Satu transaksi DB untuk seluruh langkah berikut; gagal satu = rollback semua:

1. Validasi keranjang (tidak kosong), shift aktif, meja (dine-in), pelanggan
   default, stok final, dan Σ pembayaran ≥ total.
2. `INSERT transactions` (semua total tersimpan).
3. `INSERT transaction_items` + `transaction_item_modifiers`.
4. `INSERT payments`.
5. `INSERT stock_movements` penjualan + update saldo stok.
6. `INSERT stock_movements` bahan baku (BOM) + update saldo.
7. `UPDATE tables` (terisi/kosong sesuai alur).
8. `INSERT audit_logs` (bila ada aksi sensitif: diskon > batas, edit harga).
9. `INSERT print_jobs` (struk pelanggan; kitchen ticket sudah di-enqueue saat Konfirmasi Pesanan F&B).
10. Commit. Setelah commit, UI menampilkan struk dan mengosongkan keranjang.

Kegagalan printer TIDAK membatalkan transaksi (print job tetap antre).

### Performa Target

| Aksi | Target | Kondisi ukur |
|---|---|---|
| Tambah ke keranjang | < 100 ms | 10.000 produk, tablet 7" |
| Checkout (commit) | < 1 detik | 20 item, BOM aktif, printer antre |
| Kembali bersih | < 500 ms | Setelah struk ditutup |
| Render katalog | < 300 ms | Halaman pertama 50 produk |

### Catatan Skema

Kolom `diskon_detail` (JSON rincian diskon) dan `bill_group_id` (split bill)
ditambahkan ke `transactions` melalui migrasi berikutnya sesuai aturan di 02;
skema v1 tetap berjalan untuk checkout dasar.

## Aturan Bisnis

1. Total transaksi disimpan (tidak dihitung ulang saat ditampilkan).
2. Uang selalu integer; input desimal hanya untuk qty (dikonversi ke satuan
   terkecil).
3. Urutan diskon tidak boleh diubah; voucher sebelum member.
4. Pajak dihitung setelah semua diskon.
5. Pembulatan diterapkan paling akhir dan disimpan terpisah.
6. Checkout atomik; tidak boleh ada transaksi setengah tersimpan.
7. Harga item di keranjang adalah snapshot; perubahan master tidak menyentuhnya.
8. Diskon > batas, edit harga, dan void wajib PIN + audit.
9. Keranjang kosong tidak bisa dibayar; total 0 boleh (13, T1).

## Contoh Kasus

**(a) 2 item + diskon member 10% + PPN 11% + pembulatan ratusan ke atas.**

```
Kopi Susu   2 × 18.000 = 36.000
Croissant   1 × 22.000 = 22.000
A (subtotal)           = 58.000
B (diskon manual 0)    = 58.000
C (voucher 0)          = 58.000
Member 10%             = 5.800  → D = 52.200
PPN 11% (exclusive)    = 5.742  → 57.942
Pembulatan up_100      = +58    → Total 58.000
```

Dengan mode `nearest_100` hasilnya 57.900 (R = −42). Pajak TIDAK dihitung dari
58.000 karena diskon member sudah diterapkan lebih dulu.

**(b) Split payment tunai Rp 50.000 + QRIS sisa, voucher Rp 15.000.**

```
Nasi Goreng 2 × 25.000 = 50.000
Es Teh      1 × 12.000 = 12.000
A                      = 62.000
Diskon manual          = 0      → B = 62.000
Voucher 15.000         = 15.000 → C = 47.000
Member (tanpa tier)    = 0      → D = 47.000
PPN 11%                = 5.170  → 52.170
Pembulatan up_100      = +30    → Total 52.200

Pembayaran: Tunai 50.000 + QRIS 2.200 (sisa), kembalian 0
```

Jika voucher salah dihitung setelah pajak: 62.000 + 6.820 − 15.000 = 53.820
(≠ 52.200) — inilah contoh ganda hitung yang dilarang.

## Acceptance Criteria

- [ ] Tambah produk dengan varian/modifier memvalidasi min/max dan stok.
- [ ] Scan barcode kamera dan Bluetooth menambah produk yang benar.
- [ ] Merge item hanya untuk kombinasi identik.
- [ ] Dine In tanpa meja tidak bisa checkout.
- [ ] Split payment menolak total kurang, dan menghitung kembalian sekali.
- [ ] Urutan diskon item → transaksi → voucher → member diterapkan persis.
- [ ] Pajak exclusive/inclusive dan multi-pajak sesuai rumus di atas.
- [ ] Pembulatan ke atas/bawah/terdekat menghasilkan R yang tersimpan.
- [ ] Split bill per item dan per orang menghasilkan bill draft → paid.
- [ ] Hold order dapat di-resume dan TTL tidak menghapus data.
- [ ] Checkout gagal di tengah tidak menyisakan transaksi/stok setengah jadi.
- [ ] Snapshot harga tidak berubah setelah master produk diedit.
- [ ] Target performa terukur di tablet referensi.
- [ ] Contoh (a) dan (b) menghasilkan angka yang sama di unit test.

## Referensi

- 02-database.md, 03-auth-permissions-audit.md, 04-master-data.md
- 05-inventory-purchasing.md
- 07-transactions.md, 08-printing.md
- 09-reports-dashboard.md, 10-settings.md, 11-shift-cash.md
- 13-edge-cases.md, 14-milestones.md
