# 17 — Manual Test Checklist (MVP)

Checklist pengujian manual di tablet Android + printer thermal BLE.
Lengkapi sebelum demo ke UMKM.

## Environment

- Device: [tablet, Android version]
- Printer: [model BLE, 58 mm / 80 mm]
- APK version: [dari build.gradle]
- Test date: [tanggal]

## Checklist

### 1. Setup Awal
- [ ] Install APK → aplikasi terpasang.
- [ ] Launch pertama → splash → setup owner.
- [ ] Buat owner (nama, username, PIN) → login otomatis.
- [ ] Home tampil dengan nama toko dan user.

### 2. Settings Toko
- [ ] Isi nama, alamat, telepon, email, NPWP.
- [ ] Upload logo.
- [ ] Pilih timezone WIB.
- [ ] Simpan → SnackBar sukses.

### 3. Produk & Kategori
- [ ] Buat kategori "Minuman" dengan warna.
- [ ] Buat produk "Kopi Susu" (18.000, HPP 7.000, stok awal 50).
- [ ] Upload gambar produk.
- [ ] Search/filter kategori/grid-list toggle bekerja.
- [ ] Edit produk → harga berubah, transaksi lama tidak berubah.

### 4. Printer
- [ ] Settings → Printer → Scan → device muncul.
- [ ] Connect → status "Terhubung".
- [ ] Test Print → struk tercetak.
- [ ] Pilih 58 mm, auto-print ON.

### 5. Shift
- [ ] Buka shift kas awal 100.000.
- [ ] Home menampilkan badge shift aktif.

### 6. Penjualan Tunai
- [ ] Tambah 2× Kopi Susu → total 36.000.
- [ ] Bayar tunai 50.000 → kembalian 14.000.
- [ ] Selesaikan → struk auto-print.
- [ ] Struk memuat toko, nomor, item, total, tunai, kembalian.
- [ ] Transaksi muncul di riwayat.

### 7. QRIS + Split Payment
- [ ] Upload QRIS statis di Settings → Pembayaran.
- [ ] Bayar → QRIS tampil QR + merchant.
- [ ] Split: tunai 30.000 + QRIS 20.000.
- [ ] Struk menampilkan kedua payment, badge "Campuran".

### 8. Barcode
- [ ] Scan barcode produk → masuk cart.
- [ ] Scan barcode tidak terdaftar → pesan, tidak crash.

### 9. Diskon + Pajak
- [ ] Set PPN 11% exclusive.
- [ ] Cart 100.000 → diskon 10% → PPN 9.900 → total 99.900.
- [ ] Struk menampilkan diskon + PPN.

### 10. Void
- [ ] Transaksi tunai → Void → alasan + PIN manager.
- [ ] Status VOID, stok kembali, kas shift berkurang.

### 11. Refund
- [ ] Refund 1 item, qty 1, terima barang → stok kembali.
- [ ] Refund tanpa terima barang → stok tetap.
- [ ] Status partial_refund / refund.

### 12. Tutup Shift
- [ ] Kas fisik = kas sistem → selisih 0.
- [ ] Kas fisik beda → catatan wajib + PIN manager.
- [ ] Cetak rekap.

### 13. Laporan
- [ ] Penjualan hari ini cocok dengan transaksi.
- [ ] Laba = omzet − HPP snapshot.
- [ ] Stok valuasi + mutasi.
- [ ] Dashboard kartu + chart.
- [ ] Export XLSX dan PDF terbuka.

### 14. Backup
- [ ] Backup Sekarang → file muncul.
- [ ] Share → dialog share.
- [ ] Restore → preview → ketik RESTORE → PIN owner → login ulang → data kembali.

### 15. Restore Negatif
- [ ] Shift aktif → restore ditolak.
- [ ] File rusak → restore ditolak, data lama utuh.
- [ ] Backup schema lebih baru → tombol restore disabled.

### 16. PIN
- [ ] Ubah PIN dengan PIN lama.
- [ ] Login PIN baru berhasil, PIN lama gagal.
- [ ] 5× PIN salah → terkunci sementara.

### 17. Performa
- [ ] Cold start < 3 detik.
- [ ] Katalog < 300 ms.
- [ ] Checkout < 1 detik.
- [ ] Cetak < 2 detik.

### 18. Offline
- [ ] Mode pesawat → semua fitur inti tetap jalan.
- [ ] Tidak ada error saat kembali online.

## Notes / Issues Found

[Isi setelah pengujian]

## Sign-off

Tested by: ____________ Date: ________

Approved for demo: [ ] Ya [ ] Tidak
