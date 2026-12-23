# 14 — Milestones & Definition of Done

## Tujuan

Menetapkan urutan pengerjaan OvaPOS dalam tiga milestone, syarat "selesai"
yang dapat diuji, dan urutan sesi kerja bersama AI coding agent. Dokumen ini
mencegah fitur dikerjakan di luar urutan atau dianggap selesai tanpa bukti.

## Ruang Lingkup

- Dibahas: cakupan M1–M3, dependensi, Definition of Done global dan per tipe
  fitur, gate antar milestone, anti-pattern.
- Tidak dibahas: spesifikasi detail fitur (03–12), skema DB (02), edge case
  teknis (13), jadwal kalender/anggaran.

## Spesifikasi

### Ringkasan Milestone

| Milestone | Fokus | Hasil yang bisa dipakai |
|---|---|---|
| M1 — MVP | Kasir dasar bisa berjualan offline | Login PIN, produk, checkout tunai/QRIS statis, struk, riwayat, backup lokal |
| M2 — Operasional | Toko bisa dikelola sehari-hari | Shift & kas, void/refund, staff & permission, audit, laporan, cloud backup, backend |
| M3 — Domain | Kedalaman F&B, retail, pelanggan, pembelian | Varian/modifier/BOM/meja, barcode & satuan ganda, poin, PO supplier, voucher |

Tidak ada milestone yang dikerjakan paralel tanpa izin owner. M3 hanya
dimulai setelah gate M2 lulus.

### M1 — MVP

| # | Area | Fitur wajib |
|---|---|---|
| 1 | Fondasi | Skema Drift v1 + migrasi, repository/service, tema dasar |
| 2 | Auth | Login PIN kasir/owner, logout, sesi lokal |
| 3 | Master | Produk & kategori CRUD dasar, gambar, HPP, harga jual, stok awal |
| 4 | Penjualan | Keranjang, qty, hapus item, checkout tunai, QRIS statis, diskon transaksi, pajak |
| 5 | Struk | Cetak 58 mm & 80 mm, konten dasar (toko, item, total, bayar, kembalian) |
| 6 | Transaksi | Riwayat, filter tanggal/metode, detail, cetak ulang |
| 7 | Setting | Nama toko, alamat, telepon, logo, footer struk, pajak default |
| 8 | Backup | Backup lokal manual (file DB + metadata) |
| 9 | Non-fitur | Pengujian, dokumentasi singkat, build APK rilis internal |

**Dependensi**: sesi 0 (setup project) selesai; dokumen 02 dibaca sebelum
skema dibuat; dokumen 06/08 dibaca sebelum checkout dan struk.
**Urutan kerja**: 1 → 2 → 3 → 4 → 5 → 6 → 7 → 8 → 9. Checkout (4) tidak
dimulai sebelum master produk (3) stabil karena keranjang bergantung padanya.

### M2 — Operasional

| # | Area | Fitur wajib |
|---|---|---|
| 1 | Shift & Kas | Buka/tutup shift, kas awal/akhir, selisih, cash movement |
| 2 | Kontrol Transaksi | Void & refund dengan PIN manager, alasan wajib, audit |
| 3 | Staff | CRUD staff, role, permission matrix lengkap |
| 4 | Audit | Audit log untuk aksi sensitif, viewer + filter |
| 5 | Laporan | Laporan penjualan (harian/periode/kasir/metode/produk), export XLSX & PDF |
| 6 | Dashboard | Ringkasan manager: omzet hari ini, transaksi, produk terlaris |
| 7 | Cloud Backup | Backup & restore Google Drive, enkripsi file |
| 8 | Backend | Laravel 11: health check, auth Sanctum, Scramble OpenAPI, deploy cPanel |

**Dependensi**: M1 lulus gate; transaksi M1 punya total tersimpan (untuk
laporan); permission M2 memakai tabel roles/permissions dari 02.
**Urutan kerja**: 3 → 4 → 1 → 2 → 5 → 6 → 8 → 7. Permission (3) mendahului
void/refund (2) karena keduanya butuh otorisasi; backend (8) mendahului cloud
backup (7).

### M3 — Domain

| # | Area | Fitur wajib |
|---|---|---|
| 1 | F&B | Varian, modifier, BOM, meja, kitchen ticket, hold order, split bill |
| 2 | Retail | Generator barcode, satuan ganda, import produk CSV |
| 3 | Pelanggan | Member, poin, piutang, tier |
| 4 | Pembelian | Supplier, PO, penerimaan barang, stok masuk |
| 5 | Promo | Voucher, diskon terjadwal, batas diskon |
| 6 | Laporan lanjutan | Laba kotor, stok & kartu stok, rekap pajak, dead stock |

**Dependensi**: M2 lulus gate; permission, shift, dan audit sudah stabil.
**Urutan kerja**: sesuai kebutuhan pelanggan pilot; default 1 → 4 → 3 → 5 →
2 → 6. Modul F&B dan pembelian mendahului laporan lanjutan karena
menghasilkan data sumber.

### Definition of Done Global (semua fitur)

- [ ] Kompilasi tanpa error; `flutter analyze` dan `phpstan`/`pint` bersih.
- [ ] Unit test logika bisnis (perhitungan uang, stok, diskon, pajak) lulus.
- [ ] Manual smoke test di tablet 7" dan 10" landscape tanpa overflow.
- [ ] Tidak ada regresi pada fitur milestone sebelumnya (regression test lulus).
- [ ] Kode ter-commit dengan pesan jelas (contoh `feat(checkout): bayar tunai + kembalian`).
- [ ] Error state dan empty state Bahasa Indonesia sudah ditangani.
- [ ] Tidak ada data sensitif (PIN, token) di log.

### DoD per Tipe Fitur

| Tipe | Tambahan syarat |
|---|---|
| CRUD / master data | Validasi input (wajib, unik, angka ≥ 0), soft delete sesuai aturan, pencarian & index bekerja, permission dicek, konfirmasi hapus, audit log untuk data sensitif. |
| Transaksional | Operasi multi-tabel dalam 1 transaksi DB, snapshot harga, total tersimpan (bukan dihitung ulang saat tampil), test rollback saat gagal di tengah, struk dapat dicetak ulang, tidak ada uang bertipe float. |
| Laporan / export | Angka laporan cocok dengan query data sumber, filter & periode benar (termasuk batas hari timezone toko), export XLSX/PDF dibuka tanpa error, performa < 2 detik untuk 10.000 transaksi di perangkat referensi. |
| Integrasi (printer, QRIS, Drive, backend) | Jalur sukses dan gagal diuji, timeout & retry sesuai 13, kegagalan tidak memblokir kasir, log tanpa data sensitif, versi/dokumentasi API (Scramble) diperbarui. |

### Urutan Sesi dengan AI Coding Agent

| Sesi | Input dokumen | Keluaran | Kriteria keluar |
|---|---|---|---|
| 0 | 00, 01 | Setup Flutter + Riverpod + Drift, skeleton Laravel | Build awal jalan, folder sesuai struktur |
| 1 | 02, 13, 14 | Skema DB v1, repositori dasar, konfigurasi error | Migrasi v1 dibuat, test skema lulus |
| 2 | 03, 04, 05 | Auth PIN, permission, master data, stok | Login & CRUD produk lulus DoD |
| 3 | 06, 07, 08 | Checkout, riwayat/void, cetak struk | Transaksi tunai end-to-end lulus |
| 4 | 09, 10, 11 | Laporan, setting, shift & kas | Laporan cocok dengan data uji |
| 5 | 12 | Backup & restore | Backup dipulihkan di perangkat bersih |

Satu sesi = satu batch dokumen. Jangan menggabungkan dua sesi dalam satu prompt;
output panjang dipecah per file dengan konfirmasi.

### Gate: Boleh Lanjut M2

Semua checklist ini harus hijau sebelum M2 dimulai:

- [ ] Semua fitur M1 lulus DoD global dan DoD per tipe.
- [ ] Tidak ada bug P0/P1 terbuka; P2 terdokumentasi.
- [ ] Alur jual tunai, QRIS statis, dan cetak ulang diuji di tablet fisik.
- [ ] Backup lokal dibuat dan berhasil dipulihkan di perangkat bersih.
- [ ] Struk diuji di printer 58 mm dan 80 mm.
- [ ] Migrasi v1 dari database kosong dan fixture lama lulus.
- [ ] Owner menyetujui demo M1.

Gate M2 → M3: laporan cocok dengan perhitungan manual kasir, audit log
terverifikasi, shift tutup cocok, backend ter-deploy di cPanel dengan health
check hijau, backup Drive berhasil restore.

### Anti-pattern yang Dilarang

- Jangan mengerjakan M2 sebelum M1 lulus DoD.
- Jangan memakai `float`/`double` untuk uang.
- Jangan query database langsung dari widget/UI.
- Jangan commit `.env`, `*.db`, `vendor/`, `build/`, atau file berisi token.
- Jangan menambah fitur di luar daftar milestone tanpa persetujuan; tulis
  "TBD — di luar ruang lingkup MVP" di Referensi.
- Jangan menandai fitur selesai tanpa smoke test di tablet fisik.
- Jangan menulis ulang dokumen yang sudah ada tanpa instruksi.
- Jangan mengubah stack (Flutter/Drift/Laravel) demi kenyamanan implementasi.

## Aturan Bisnis

1. Satu milestone = satu siklus rilis intern; jangan mencampur fitur M2 ke build M1.
2. Fitur yang gagal DoD dikembalikan ke status "belum selesai", bukan diberi pengecualian.
3. Setiap pengecualian (mis. printer model tertentu) wajib ditulis, disetujui owner, dan punya workaround.
4. Urutan dependensi boleh disesuaikan, tetapi arah (M1 → M2 → M3) tidak boleh dibalik.
5. Estimasi bersifat relatif (S/M/L); tanggal hanya ditetapkan setelah gate terakhir lulus.

## Contoh Kasus

**Kasus 1 — Permintaan QRIS dinamis di M1.**
Input: owner meminta QRIS dinamis saat M1 berjalan.
Output: ditolak untuk M1 ("QRIS statis" adalah cakupan M1), dicatat sebagai
TBD/kandidat M2–M3, tidak mengubah gate. Bila disetujui pindah milestone,
owner menandatangani perubahan cakupan dan gate diperbarui.

**Kasus 2 — Laporan belum akurat.**
Input: laporan omzet M2 menampilkan Rp 1.000.000, perhitungan manual kasir
Rp 1.050.000.
Output: DoD laporan GAGAL; M3 tidak boleh dimulai; selisih ditelusuri
(transaksi void, pajak, pembulatan), diperbaiki, lalu laporan diuji ulang
dengan data uji yang sama.

## Acceptance Criteria

- [ ] Setiap milestone di atas punya daftar fitur yang dapat dicentang.
- [ ] DoD global dan per tipe tercantum di setiap sesi kerja.
- [ ] Gate M1 → M2 dan M2 → M3 dipakai sebagai syarat, bukan saran.
- [ ] Urutan sesi 0–5 sesuai batch dokumen yang ditetapkan.
- [ ] Tidak ada fitur M2/M3 yang dikerjakan sebelum gate sebelumnya lulus.
- [ ] Anti-pattern di atas tercantum di panduan kontribusi tim.

## Referensi

- 00-README.md, 01-tech-architecture.md
- 02-database.md, 13-edge-cases.md
- 03-auth-permissions-audit.md s.d. 12-backup-restore.md
- TBD — CI/CD produksi penuh dan multi-device sync: di luar ruang lingkup MVP.
