# Dokumentasi OvaPOS — Indeks & Konvensi

Dokumen ini adalah **kontrak utama** proyek. Setiap file `.md` lain adalah
spesifikasi satu area fungsional. Berikan ke AI coding agent berurutan, JANGAN
sekaligus semua.

## Daftar File

| No | File | Isi | Sesi |
|----|------|-----|------|
| 00 | README.md | Indeks & konvensi | Selalu |
| 01 | tech-architecture.md | Stack, offline-first, NFR | 1 |
| 02 | database.md | Skema DB, migrasi | 1 |
| 03 | auth-permissions-audit.md | Login, permission, audit | 2 |
| 04 | master-data.md | Produk, kategori, pelanggan, staff, supplier, meja | 2–3 |
| 05 | inventory-purchasing.md | Stok, mutasi, opname, BOM, PO | 3–4 |
| 06 | sales-checkout.md | Keranjang, checkout, bayar, diskon, pajak | 4–5 |
| 07 | transactions.md | Riwayat, void, refund, edit, hapus | 5 |
| 08 | printing.md | Printer, struk, kitchen ticket | 5–6 |
| 09 | reports-dashboard.md | Dashboard, laporan, export | 6–7 |
| 10 | settings.md | Toko, pajak, diskon, voucher, printer | 6 |
| 11 | shift-cash.md | Shift, kas, cash drawer | 7 |
| 12 | backup-restore.md | Backup, restore, export | 7 |
| 13 | edge-cases.md | Edge case lintas fitur | Selalu |
| 14 | milestones.md | Milestone, DoD, urutan kerja | Selalu |

## Konvensi Wajib (berlaku di semua file)

- **Bahasa UI**: Indonesia. **Mata uang**: Rupiah, format `Rp 1.234.567` dan ketika 0 mencapai 3 titik dibelakang otomatis memakai titik contoh ketika ketik 3000 langsung mask 3.000 tapi masuk ke 
database tetep 3000 tanpa titik
- **Uang**: simpan **INTEGER** Rupiah. JANGAN float/double. Semua perhitungan
  (subtotal, diskon, pajak, total, kembalian) pakai integer.
- **Waktu**: simpan **UTC** di DB, tampilkan timezone lokal (WIB/WITA/WIT).
- **Akses DB**: lewat repository/service, JANGAN dari widget/UI.
- **Atomic**: operasi >1 tabel harus dalam 1 transaksi DB.
- **Soft delete**: transaksi, produk yang pernah terjual, pelanggan dengan
  riwayat, staff dengan transaksi → flag `deleted_at`, BUKAN hard delete.
- **Audit log**: semua aksi sensitif (void, refund, hapus, edit transaksi,
  diskon > batas, ubah produk/harga, restore) WAJIB tercatat.
- **Error**: pesan jelas, actionable, Bahasa Indonesia.
- **Kode**: runnable, bukan pseudocode.

## Aturan untuk AI Coding Agent

1. Baca SEMUA file yang dikirim sebelum menulis kode.
2. Ambiguitas → **tanya dulu**, jangan menebak.
3. Ikuti stack & library yang sudah ditentukan. Jangan ganti tanpa izin.
4. Setiap respons berisi: kode lengkap + penjelasan (max 3 baris/file) + daftar file.
5. Jangan kerjakan milestone lebih tinggi sebelum milestone sebelumnya lulus DoD.
6. Output panjang → pecah per file, konfirmasi ke user.