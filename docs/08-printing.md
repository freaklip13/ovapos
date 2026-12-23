# 08 — Printing (Thermal 58mm & 80mm)

## Tujuan

Mendefinisikan dukungan printer thermal ESC/POS, pairing Bluetooth, tata letak
struk otomatis, elemen struk yang dapat di-toggle, kitchen ticket, logika
retry/antrean, dan fallback tanpa printer. Dokumen ini memastikan struk rapi
di 58 mm maupun 80 mm dan kegagalan cetak tidak pernah menggagalkan transaksi.

## Ruang Lingkup

- Dibahas: dukungan printer, pairing, layout, konten struk, QR, kitchen
  ticket, auto-print, retry & queue, test print, fallback, contoh output.
- Tidak dibahas: pembuatan transaksi (06), void/refund (07), pengaturan umum
  (10), driver printer khusus vendor.

## Spesifikasi

### Dukungan Printer

| Parameter | 58 mm | 80 mm |
|---|---|---|
| Karakter per baris (font A) | 32 | 48 |
| Lebar bitmap (dots) | 384 | 576 |
| Lebar kertas | 58 mm | 80 mm |
| Perintah | ESC/POS | ESC/POS |
| Koneksi | Bluetooth Classic (SPP) & BLE | Bluetooth Classic (SPP) & BLE |

- Gunakan `esc_pos_utils_plus` untuk generator perintah dan
  `flutter_blue_plus` untuk BLE/Bluetooth.
- Printer USB/OTG di luar ruang lingkup MVP (TBD).
- Izin Android: `BLUETOOTH_CONNECT`/`BLUETOOTH_SCAN` (Android 12+), lokasi
  (Android ≤ 11). Tanpa izin: tampilkan pesan actionable, bukan crash.
- Encoding teks: ESC/POS code page yang mendukung karakter Indonesia
  (ASCII-safe; hindari emoji).

### Pairing & Koneksi

1. Pengaturan → Printer → "Cari Printer".
2. Tampilkan daftar perangkat (sudah dipairing + hasil scan), dengan nama,
   MAC/ID, dan tipe koneksi.
3. Pilih perangkat → connect (timeout 10 detik).
4. Test print otomatis ditawarkan.
5. Simpan preferensi per peran: `printer_role = struk` dan `kitchen` (opsional).

Auto-reconnect saat aplikasi dibuka bila setting aktif; indikator status printer
(terhubung/putus) di header kasir. Maksimal satu printer struk + satu kitchen
aktif. Koneksi ulang memakai perangkat tersimpan; jika gagal 3× tampilkan
panduan (nyalakan printer, dekatkan, cek pairing).

### Layout & Auto-sizing

Lebar `W` = 32 (58 mm) atau 48 (80 mm).

- Kolom harga kanan rata, lebar tetap 10 karakter (cukup untuk Rp 1.234.567).
- Nama item: lebar `W − 4 (qty) − 10 (harga) − 1`; wrap maksimal 2 baris,
  baris kedua dengan indentasi, lebih dari itu dipotong dengan `…`.
- Modifier: indentasi 3 spasi, prefix `+ `, tanpa harga (harga sudah masuk
  item), wrap maksimal 1 baris.
- Total: label kiri, nilai kanan, baris tebal untuk `TOTAL`.
- Separator: `-` sepanjang `W`.
- Semua uang diformat `1.234.567` (tanpa "Rp" di kolom kanan, "Rp" di total
  besar bila muat).
- Header toko rata tengah (`center`), dipotong bila melebihi `W`.

Helper yang wajib tersedia (spec, bukan implementasi): `lineLR(left, right)`,
`wrapName(name, maxWidth, maxLines)`, `formatMoney(int)`, `separator(W)`.

### Elemen Struk (Toggle di Pengaturan)

| Elemen | Default | Sumber |
|---|---|---|
| Logo toko | Mati | `store.logo_path`, bitmap 1-bit, max 384/576 dots |
| Nama toko | Nyala | setting |
| Alamat | Nyala | setting |
| Telepon | Nyala | setting |
| Email | Mati | setting |
| NPWP | Mati | setting |
| Nomor struk | Nyala | `transactions.nomor` |
| Tanggal-jam | Nyala | Waktu lokal toko `dd/MM/yyyy HH:mm` |
| Kasir | Nyala | nama kasir |
| Sumber order | Nyala | Dine In/Take Away/platform |
| Nomor meja | Nyala (F&B) | meja |
| Item + varian | Nyala | snapshot |
| Modifier | Nyala | snapshot |
| Subtotal | Nyala | transaksi |
| Diskon (label + nominal) | Nyala | per komponen |
| Pajak (label + nominal) | Nyala | per pajak |
| Service charge | Nyala bila aktif | transaksi |
| Total | Nyala | transaksi |
| Metode bayar | Nyala | payments |
| Jumlah bayar | Nyala | payments |
| Kembalian | Nyala | transaksi |
| Nama pelanggan | Mati | pelanggan |
| QR code | Mati | QRIS statis atau link verifikasi |
| Header text custom | Mati | setting |
| Footer text custom | Nyala | setting |
| Ucapan terima kasih | Nyala | setting |

### Urutan Blok Struk

1. Header: logo, identitas toko, header text custom.
2. Meta: nomor struk, tanggal-jam, kasir, sumber order, meja.
3. Item: nama (+varian), modifier, qty × harga, subtotal baris.
4. Ringkasan: subtotal, diskon per komponen, pajak, service, pembulatan,
   total.
5. Pembayaran: metode + nominal per baris, kembalian.
6. Pelanggan (bila toggle) dan QR code.
7. Footer text, ucapan terima kasih.

### QR Code

- **QRIS statis**: gambar yang di-upload di setting ditampilkan sebagai
  bitmap; tidak di-generate ulang.
- **Link verifikasi struk**: hanya bila online + backend aktif; generate
  dengan `qr_flutter` (atau setara) → bytes → perintah ESC/POS image.
- Ukuran maksimal 200×200 dots (58 mm) / 300×300 dots (80 mm), error
  correction M. Bila URL terlalu panjang, fallback ke teks link.
- Untuk M1 dan M2, QR di struk hanya QRIS statis (dari setting). Link
  verifikasi `https://ovapos.id/r/{nomor}` ditunda ke M3 (butuh backend
  endpoint).

### Kitchen Ticket

- Printer terpisah (opsional), format sama 58/80.
- Hanya item makanan/minuman (kategori atau flag `kitchen = true`); TANPA harga.
- Nama produk + modifier ditebalkan dan font lebih besar (double height bila
  didukung).
- Nomor meja / sumber order / nomor order ditampilkan besar di atas.
- Auto-print saat order dikonfirmasi (bukan saat bayar), termasuk hold resume.
- Cetak ulang kitchen ticket dari detail transaksi.

### Auto-print

| Event | Dokumen | Printer | Syarat |
|---|---|---|---|
| Checkout `paid` | Struk pelanggan | Struk | Toggle auto-print struk |
| Order dikonfirmasi | Kitchen ticket | Kitchen | Toggle + printer kitchen |
| Void | Struk void (opsional) | Struk | Toggle |
| Refund | Struk refund | Struk | Toggle |
| Test print | Contoh struk | Dipilih | Manual |

### Retry Logic & Queue

State job: `pending` → `printing` → `printed` | `failed` | `skipped`.

- Disconnect/timeout saat cetak: retry otomatis 2× setelah percobaan awal
  (total 3 percobaan) dengan jeda 500 ms (rujuk 13 P1–P4).
- Jika tetap gagal: dialog "Cetak gagal. Printer terputus." dengan tombol
  **Cetak ulang** dan **Lewati**.
- Antrean FIFO maksimal 5 job. Bila penuh: job baru ditolak dengan pesan
  "Antrean cetak penuh. Cetak ulang nanti atau bagikan struk digital." dan
  transaksi tetap tersimpan.
- Antrean persisten melewati restart aplikasi; saat printer reconnect,
  job `pending` di-retry otomatis.
- Job `kitchen` yang gagal tidak memblokir job `struk`.

Field `print_jobs`: `id`, `transaction_id` (nullable), `tipe` (`struk`,
`kitchen`, `void`, `refund`, `test`), `printer_role`, `payload` (blob ESC/POS),
`status`, `retry_count`, `last_error`, `created_at`, `printed_at`. Tabel ini
adalah ekstensi skema; tambahkan lewat migrasi sesuai aturan 02 sebelum fitur
printing dirilis.

### Test Print

Tombol "Test Print" di pengaturan printer: koneksi, model, dan contoh struk
dengan identitas toko. Hasil: "Berhasil" atau pesan error spesifik
(timeout/izin/kertas).

### Fallback Tanpa Printer

- Transaksi tetap berjalan normal.
- Struk dapat dipratinjau di layar dan di-share sebagai PDF atau teks
  (`share_plus`), atau disimpan ke file.
- Status transaksi menampilkan "Struk: belum dicetak" dan dapat dicetak
  ulang kapan saja.

### Contoh Output Struk

58 mm (32 karakter):

```
            TOKO OVA
       Jl. Merdeka No. 10
            Bandung
      Telp 0812-3456-7890
--------------------------------
No: TRX-20261223-0001
23/12/2026 10:15     Kasir: Budi
Dine In - Meja A1
--------------------------------
2x Kopi Susu              46.000
   + Extra Shot
1x Croissant              22.000
--------------------------------
Subtotal                  68.000
Diskon Member 10%         -6.800
PPN 11%                    6.732
Pembulatan                    68
--------------------------------
TOTAL                     68.000
Tunai                     50.000
QRIS                      18.000
Kembalian                      0
--------------------------------
Pelanggan: Siti
          Terima kasih
 Simpan struk ini sebagai bukti
```

80 mm (48 karakter):

```
                    TOKO OVA
               Jl. Merdeka No. 10
                    Bandung
              Telp 0812-3456-7890
   toko@ovapos.id  NPWP 01.234.567.8-901.000
------------------------------------------------
No: TRX-20261223-0001
23/12/2026 10:15                     Kasir: Budi
Dine In - Meja A1
------------------------------------------------
2x Kopi Susu                              46.000
   + Extra Shot
1x Croissant                              22.000
------------------------------------------------
Subtotal                                  68.000
Diskon Member 10%                         -6.800
PPN 11%                                    6.732
Pembulatan                                    68
------------------------------------------------
TOTAL                                     68.000
Tunai                                     50.000
QRIS                                      18.000
Kembalian                                      0
------------------------------------------------
Pelanggan: Siti
QR: https://ovapos.id/r/TRX-20261223-0001
                  Terima kasih
         Simpan struk ini sebagai bukti
```

## Aturan Bisnis

1. Kegagalan cetak tidak pernah membatalkan transaksi.
2. Job cetak dibuat dalam transaksi DB checkout (06) agar tidak hilang.
3. Antrean FIFO maksimal 5; tidak ada cetak ganda untuk job yang sama.
4. Nama item maksimal 2 baris; harga selalu rata kanan.
5. Kitchen ticket tanpa harga dan hanya item dapur.
6. QR hanya dicetak bila toggled dan datanya tersedia.
7. Semua teks struk berasal dari snapshot transaksi, bukan master terkini.

## Contoh Kasus

**Kasus 1 — Printer putus saat struk.**
Input: checkout sukses, printer terputus saat mencetak. Output: transaksi
`paid`, job `failed` setelah 2 retry, dialog "Cetak ulang"/"Lewati"; pilih
Cetak ulang setelah printer tersambung → struk tercetak sekali.

**Kasus 2 — Antrean penuh.**
Input: 5 job pending, kasir menyelesaikan transaksi ke-6. Output: transaksi
tetap tersimpan; pesan antrean penuh; kasir membagikan struk PDF atau
menunggu antrean kosong.

**Kasus 3 — Nama produk panjang di 58 mm.**
Input: "Nasi Goreng Spesial dengan Telur Mata Sapi" (43 karakter).
Output: 2 baris wrap, sisa dipotong `…`, harga tetap di kolom kanan.

## Acceptance Criteria

- [ ] Struk 58 mm selalu ≤ 32 karakter per baris, 80 mm ≤ 48.
- [ ] Harga rata kanan dan tidak terpotong untuk nominal hingga 9 digit.
- [ ] Nama panjang wrap maksimal 2 baris dengan ellipsis.
- [ ] Semua elemen toggle di atas tersedia di pengaturan.
- [ ] Pairing, connect, simpan preferensi, dan auto-reconnect berfungsi.
- [ ] Kitchen ticket tanpa harga dan auto-print saat order dikonfirmasi.
- [ ] Retry 2× dengan jeda 500 ms, lalu dialog Cetak ulang/Lewati.
- [ ] Antrean FIFO maksimal 5 dan bertahan setelah restart.
- [ ] Test print menampilkan hasil atau error spesifik.
- [ ] Tanpa printer, struk bisa dipratinjau dan di-share PDF/teks.
- [ ] Contoh output di atas dapat direproduksi oleh generator struk.

## Referensi

- 02-database.md, 06-sales-checkout.md, 07-transactions.md
- 10-settings.md, 13-edge-cases.md, 14-milestones.md
