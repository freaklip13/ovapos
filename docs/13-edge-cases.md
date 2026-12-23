# 13 — Edge Cases & Error Handling

## Tujuan

Mendefinisikan perilaku aplikasi saat kondisi tidak normal (perangkat, jaringan,
data, pengguna) agar tidak terjadi kehilangan data atau kesalahan uang.
Dokumen ini adalah rujukan wajib untuk implementasi dan pengujian lintas fitur.

## Ruang Lingkup

- Dibahas: kasus gagal perangkat, pembayaran, stok, transaksi, diskon, pajak,
  sesi pengguna, restore, dan domain.
- Tidak dibahas: detail UI per layar (lihat 06–12), skema tabel (02), alur
  normal tiap fitur.
- Tanda **⚠️ CRITICAL** = berpotensi kehilangan data atau kesalahan uang;
  wajib punya test otomatis dan dicatat di `audit_logs` bila relevan.

## Spesifikasi

Format setiap entri: **Skenario** → **Ekspektasi** → **Handling**.
"Handling" menyebut siapa yang bertindak (sistem/kasir/manager), apa yang
ditampilkan (pesan Bahasa Indonesia), dan apa yang disimpan.

### 13.1 Printer

#### P1. Printer terputus saat cetak
- **Skenario**: Koneksi Bluetooth/USB printer lepas di tengah pencetakan struk.
- **Ekspektasi**: Transaksi sudah tersimpan; struk dapat dicetak ulang; tidak ada pembayaran ganda.
- **Handling**: Sistem menandai job cetak `gagal` dan menyimpannya di antrean cetak lokal, menampilkan "Printer terputus. Sambungkan ulang lalu coba lagi." Kasir boleh lanjut; cetak ulang dari detail transaksi.

#### P2. Printer sibuk
- **Skenario**: Printer masih mencetak job sebelumnya saat job baru dikirim.
- **Ekspektasi**: Job tidak hilang dan tidak tercetak dua kali.
- **Handling**: Sistem mengantrekan job (`pending`) dan memproses berurutan; menampilkan "Printer sedang sibuk, struk akan dicetak otomatis." Kasir tidak perlu menekan cetak lagi.

#### P3. Kertas habis
- **Skenario**: Printer melaporkan kertas habis atau hasil cetak kosong/terpotong.
- **Ekspektasi**: Kasir tahu struk belum lengkap; data transaksi tidak terpengaruh.
- **Handling**: Sistem menampilkan "Kertas printer habis. Isi kertas lalu cetak ulang." Job tetap `gagal` sampai dicetak ulang; kasir memverifikasi struk fisik.

#### P4. Retry gagal berulang / app restart
- **Skenario**: Cetak gagal 3×, lalu aplikasi ditutup dan dibuka kembali.
- **Ekspektasi**: Antrean cetak bertahan setelah restart; tidak terjadi cetak ganda.
- **Handling**: Sistem menyimpan antrean di DB, mencoba maksimal 3× otomatis dengan jeda, lalu menampilkan tombol "Cetak Ulang" manual. Kasir memutuskan; setiap percobaan dicatat dengan status akhir.

### 13.2 QRIS

#### Q1. QRIS timeout
- **Skenario**: Permintaan status pembayaran QRIS tidak menerima respons dalam batas waktu (default 60 detik).
- **Ekspektasi**: Transaksi TIDAK otomatis dianggap lunas maupun gagal.
- **Handling**: Sistem menampilkan "Status pembayaran belum diketahui. Periksa mutasi QRIS sebelum menutup transaksi." Transaksi tetap `draft`/`pending` dengan `payments.status = pending`; kasir atau manager memverifikasi manual (cek mutasi), lalu menandai lunas atau batal.

#### Q2. QRIS gagal bayar
- **Skenario**: Penyedia mengembalikan status `failed`/`expired`, atau nominal tidak sesuai.
- **Ekspektasi**: Total tidak berubah; tidak ada struk lunas.
- **Handling**: Sistem menampilkan "Pembayaran QRIS gagal. Coba metode lain atau ulangi." Payment `gagal` disimpan untuk jejak; kasir memilih metode lain. Bila dana sudah terpotong, manager menangani refund manual dan mencatat audit log.

#### Q3. Offline (fallback ke QRIS statis)
- **Skenario**: Tidak ada internet saat memilih QRIS.
- **Ekspektasi**: Kasir tetap bisa menerima pembayaran dengan QRIS statis milik toko.
- **Handling**: Sistem menampilkan "Tidak ada koneksi. Gunakan QRIS statis dan pastikan pembayaran masuk." Gambar QRIS statis dari settings ditampilkan; kasir mengonfirmasi manual bahwa dana masuk sebelum menutup transaksi. Status disimpan sebagai `qris_manual` + nama kasir.

#### Q4. Nominal QRIS 0 atau tidak cocok
- **Skenario**: Total transaksi Rp 0 atau nominal yang diminta tidak sama dengan total.
- **Ekspektasi**: QRIS dinamis tidak dibuat untuk nominal 0; nominal wajib = total.
- **Handling**: Sistem memblokir tombol QRIS bila total ≤ 0, menampilkan "Total Rp 0, tidak perlu pembayaran." Bila nominal mismatch, transaksi tidak ditutup sebagai lunas.

### 13.3 Kamera & Barcode

#### K1. Kamera tidak tersedia
- **Skenario**: Perangkat tidak memiliki kamera atau kamera dipakai aplikasi lain.
- **Ekspektasi**: Penjualan tetap bisa dilakukan tanpa scan.
- **Handling**: Sistem menampilkan "Kamera tidak tersedia. Cari produk secara manual." Kasir melanjutkan dengan pencarian nama/SKU.

#### K2. Izin kamera ditolak
- **Skenario**: Pengguna menolak izin kamera.
- **Ekspektasi**: Tidak ada crash; scan tidak aktif.
- **Handling**: Sistem menampilkan "Izin kamera diperlukan untuk scan barcode." dengan tombol "Buka Pengaturan" dan fallback pencarian manual.

#### K3. Barcode tidak terbaca
- **Skenario**: Barcode rusak/tidak dikenal setelah beberapa kali scan.
- **Ekspektasi**: Kasir tidak terjebak di layar scan.
- **Handling**: Sistem menampilkan "Barcode tidak dikenali: <kode>." Kasir dapat mencari produk manual atau menambah produk baru (bila punya izin).

### 13.4 Penyimpanan & Backup

#### S1. Storage penuh
- **Skenario**: Ruang penyimpanan perangkat habis saat transaksi atau menyimpan gambar.
- **Ekspektasi**: Transaksi inti tetap tersimpan; tidak ada data setengah jadi.
- **Handling**: Sistem membatalkan operasi non-kritis (mis. simpan gambar produk), menampilkan "Penyimpanan penuh. Hapus file atau backup lalu bersihkan data lama." Transaksi tetap diproses karena ditulis dalam satu transaksi DB; bila DB sendiri gagal ditulis, tampilkan error dan JANGAN cetak struk.

#### S2. Database korup ⚠️ CRITICAL
- **Skenario**: SQLite gagal dibuka atau `integrity_check` gagal saat start.
- **Ekspektasi**: Aplikasi tidak menghapus data diam-diam dan tidak menjual dengan data rusak.
- **Handling**: Sistem menampilkan layar pemulihan: "Database bermasalah. Pulihkan dari backup terakhir?" dengan opsi restore backup atau ekspor file DB untuk diperiksa. Backup otomatis terakhir dipakai lebih dulu; kejadian dicatat.

#### S3. Backup gagal
- **Skenario**: Backup lokal/Drive gagal (penuh, izin, jaringan).
- **Ekspektasi**: Data asli tidak terpengaruh; status backup gagal terlihat.
- **Handling**: Sistem menampilkan "Backup gagal: <alasan>. Data Anda tetap aman." Baris `backups` disimpan dengan `status = gagal`; owner dapat mencoba lagi.

### 13.5 Daya & Jam Sistem

#### PW1. Tablet mati mendadak saat transaksi ⚠️ CRITICAL
- **Skenario**: Daya habis saat transaksi sedang diproses.
- **Ekspektasi**: Tidak ada transaksi setengah tersimpan (no partial write).
- **Handling**: Sistem menulis transaksi + item + payment + mutasi stok dalam satu transaksi DB; SQLite rollback otomatis saat dibuka kembali. Setelah menyala, kasir melihat notifikasi "Ada transaksi yang belum selesai" dari draf `hold`/`draft` bila ada; struk tidak pernah tercetak sebelum commit.

#### PW2. Tablet mati saat cetak struk
- **Skenario**: Daya habis ketika printer sedang mencetak.
- **Ekspektasi**: Transaksi tetap lunas di DB; hanya struk yang tidak lengkap.
- **Handling**: Sistem menandai job cetak `gagal` saat start ulang; kasir mencetak ulang dari detail transaksi. Tidak ada perubahan pada transaksi.

#### C1. Jam sistem salah
- **Skenario**: Selisih jam perangkat terhadap NTP lebih dari 5 menit saat online.
- **Ekspektasi**: Waktu transaksi konsisten untuk laporan dan shift.
- **Handling**: Sistem menampilkan "Jam perangkat tidak akurat. Perbaiki waktu agar laporan benar." dan mencatat selisih di audit log. Bila mode cloud aktif, waktu server dipakai sebagai acuan; saat offline, kasir tetap bisa berjualan dengan peringatan.

### 13.6 Stok

#### ST1. Jual saat stok 0
- **Skenario**: Produk `track_stock = 1` dengan stok 0 ditambahkan ke keranjang.
- **Ekspektasi**: Sesuai setting toko (`stock.allow_negative`), default TIDAK diizinkan.
- **Handling**: Sistem menampilkan "Stok habis. Sisa 0." dan memblokir penambahan; bila setting mengizinkan, tampilkan konfirmasi "Stok akan minus. Lanjutkan?" dan catat mutasi negatif.

#### ST2. Stok menjadi minus
- **Skenario**: Stok negatif terjadi karena penjualan bersamaan, BOM, atau opname.
- **Ekspektasi**: Selisih terlihat dan bisa diperbaiki, bukan disembunyikan.
- **Handling**: Sistem menandai produk di laporan stok ("stok minus") dan menampilkan badge di master produk. Manager melakukan opname/adjustment; semua mutasi tercatat di `stock_movements`.

#### ST3. Refund melebihi stok terjual
- **Skenario**: Kasir mencoba refund qty > qty yang terjual pada item.
- **Ekspektasi**: Refund tidak boleh melebihi `qty − qty_refund`.
- **Handling**: Sistem memblokir dengan "Jumlah refund melebihi yang terjual (maks 2)." dan mengunci input; refund sebagian mengembalikan stok sesuai qty refund.

#### ST4. Opname selisih besar
- **Skenario**: Hasil opname berbeda >10% atau >20 unit dari stok sistem.
- **Ekspektasi**: Selisih besar tidak langsung diterapkan tanpa persetujuan.
- **Handling**: Sistem menampilkan ringkasan selisih dan meminta PIN manager. Bila disetujui, adjustment disimpan + audit log; bila ditolak, tidak ada perubahan.

### 13.7 Transaksi

#### T1. Total 0 (diskon 100%)
- **Skenario**: Diskon membuat total Rp 0.
- **Ekspektasi**: Transaksi boleh selesai tanpa payment tunai/QRIS, tetapi tercatat.
- **Handling**: Sistem menyimpan transaksi `paid` dengan `payments` metode sesuai kebijakan (default: tanpa payment, total 0), mencetak struk "Total Rp 0", dan mencatat audit log bila diskon melebihi batas.

#### T2. Pelanggan kosong
- **Skenario**: Kasir tidak memilih pelanggan.
- **Ekspektasi**: Transaksi tetap valid.
- **Handling**: Sistem memakai pelanggan default "Pelanggan Umum" (ID tetap, bukan null) agar laporan dan piutang konsisten.

#### T3. Meja wajib untuk Dine In
- **Skenario**: Tipe order `dine_in` tanpa meja.
- **Ekspektasi**: Tidak bisa checkout.
- **Handling**: Sistem menampilkan "Pilih meja untuk pesanan Dine In." dan memblokir tombol bayar sampai meja dipilih (meja `terisi` saat transaksi dibuka).

#### T4. Edit transaksi setelah bayar ⚠️ CRITICAL
- **Skenario**: Kasir/manager ingin mengubah item setelah transaksi lunas.
- **Ekspektasi**: Perubahan tidak mengubah struk lama diam-diam.
- **Handling**: Sistem mewajibkan PIN manager, menyimpan `data_sebelum`/`data_sesudah` di audit log, menyesuaikan stok via mutasi koreksi, dan menandai transaksi "diedit" pada detail. Bila sudah tercetak, kasir menawarkan cetak struk koreksi.

#### T5. Hapus transaksi yang sudah masuk laporan ⚠️ CRITICAL
- **Skenario**: Transaksi `paid` akan dihapus dari riwayat.
- **Ekspektasi**: Tidak ada hard delete; laporan historis tidak berubah angkanya.
- **Handling**: Sistem hanya mengizinkan "void/arsip" dengan PIN manager + alasan, mencatat audit log, dan mempertahankan baris transaksi (status `void`, `deleted_at` diisi sesuai aturan). Laporan menampilkan transaksi void secara terpisah, bukan menghilangkannya.

### 13.8 Diskon, Voucher, Pajak

#### D1. Voucher kadaluarsa
- **Skenario**: Kode voucher diinput setelah `selesai_at`.
- **Ekspektasi**: Voucher ditolak.
- **Handling**: Sistem menampilkan "Voucher sudah kadaluarsa." dan tidak menerapkan diskon.

#### D2. Voucher melebihi batas
- **Skenario**: Kuota habis, melebihi maks per pelanggan, atau min belanja tidak terpenuhi.
- **Ekspektasi**: Voucher ditolak dengan alasan spesifik.
- **Handling**: Sistem menampilkan "Voucher tidak bisa dipakai: <alasan>." Voucher tidak ditandai terpakai.

#### D3. Diskon > 100%
- **Skenario**: Diskon kombinasi (voucher + manual) melebihi total.
- **Ekspektasi**: Total tidak boleh negatif.
- **Handling**: Sistem membatasi diskon maksimal = subtotal (total minimal 0), menampilkan "Diskon melebihi total. Disesuaikan menjadi Rp <subtotal>." Diskon di atas batas tetap memerlukan PIN manager + audit log.

#### TX1. Pembulatan pajak
- **Skenario**: Pajak 11% dari subtotal menghasilkan pecahan (contoh 6.930,5).
- **Ekspektasi**: Hasil selalu integer Rupiah dan konsisten di struk/laporan.
- **Handling**: Sistem membulatkan ke bawah (floor) untuk komponen pajak per transaksi, lalu menyimpan `pajak` hasil akhir; selisih pembulatan masuk kolom `pembulatan` bila kebijakan toko membulatkan total ke ratusan. Rumus yang dipakai didokumentasikan di settings dan tidak dihitung ulang saat tampil.

#### TX2. Pajak inclusive vs exclusive
- **Skenario**: Toko mengubah tipe pajak dari exclusive ke inclusive.
- **Ekspektasi**: Harga jual yang tampil tidak berubah makna diam-diam.
- **Handling**: Sistem memakai setting pajak saat transaksi dibuat dan menyimpan snapshot `pajak` di transaksi. Perubahan setting hanya berlaku untuk transaksi baru; transaksi lama tidak dihitung ulang. Struk mencantumkan "harga sudah termasuk pajak" untuk inclusive.

### 13.9 Multi-user & Sesi

#### U1. Kasir logout paksa
- **Skenario**: Manager menonaktifkan akun kasir saat kasir masih login.
- **Ekspektasi**: Sesi berakhir pada aksi berikutnya.
- **Handling**: Sistem memeriksa `is_active` setiap aksi; bila non-aktif, tampilkan "Akun Anda dinonaktifkan. Hubungi manager." dan kembali ke layar login. Transaksi yang sudah tersimpan tetap ada.

#### U2. Auto-logout saat transaksi belum selesai
- **Skenario**: Sesi habis karena idle saat keranjang masih berisi.
- **Ekspektasi**: Keranjang tidak hilang tanpa jejak.
- **Handling**: Sistem menyimpan keranjang sebagai `hold` (dengan kasir pemilik) sebelum logout, menampilkan "Sesi berakhir. Pesanan disimpan sementara." Setelah login kembali, kasir dapat melanjutkan pesanan tersebut.

#### L1. PIN salah 5×
- **Skenario**: PIN salah lima kali berturut-turut.
- **Ekspektasi**: Akun terkunci sementara, bukan permanen.
- **Handling**: Sistem mengunci 1 menit lalu 5 menit (backoff), menampilkan "PIN salah 5×. Coba lagi dalam 1 menit." Percobaan dicatat di audit log.

#### L2. Akun non-aktif
- **Skenario**: Login dengan akun `is_active = 0`.
- **Ekspektasi**: Ditolak.
- **Handling**: Sistem menampilkan "Akun tidak aktif. Hubungi manager." tanpa membocorkan apakah PIN benar.

#### L3. Sesi expired
- **Skenario**: Token/sesi perangkat kedaluwarsa saat akses backend.
- **Ekspektasi**: Aplikasi tetap bisa berjualan offline.
- **Handling**: Sistem menampilkan "Sesi berakhir, silakan login ulang" untuk fitur cloud; transaksi lokal tidak diblokir dan sync ditunda sampai login ulang.

### 13.10 Restore & Sync

#### B1. Restore dari versi skema lebih baru
- **Skenario**: Backup berasal dari `schema_version` > versi aplikasi saat ini.
- **Ekspektasi**: Ditolak, bukan dirusak.
- **Handling**: Sistem menampilkan "Backup dibuat aplikasi versi lebih baru. Perbarui aplikasi terlebih dahulu." Tidak ada data yang ditimpa.

#### B2. Restore data lebih lama (overwrite) ⚠️ CRITICAL
- **Skenario**: Backup lama dipulihkan di atas data yang lebih baru.
- **Ekspektasi**: Pengguna sadar data saat ini akan ditimpa.
- **Handling**: Sistem menampilkan tanggal & ringkasan backup, membuat backup otomatis data saat ini, meminta konfirmasi + PIN owner, lalu restore dalam transaksi. Hasil restore dicatat di audit log.

### 13.11 Login, Harga, Domain

#### H1. Perubahan harga produk
- **Skenario**: Harga produk diubah setelah ada transaksi lama.
- **Ekspektasi**: Transaksi lama tidak berubah.
- **Handling**: Sistem memakai snapshot `harga_jual`/`harga_modal` di `transaction_items`; laporan lama tetap. Perubahan harga produk dicatat di audit log.

#### MD1. Konflik edit produk multi-device
- **Skenario**: Dua perangkat mengubah produk yang sama saat sync nanti diaktifkan.
- **Ekspektasi**: Tidak ada kehilangan data diam-diam.
- **Handling**: Backend memakai `updated_at` terbaru ("server menang") dan menyimpan versi kalah di audit log; perangkat menerima data terbaru dan menampilkan notifikasi "Produk X diperbarui dari perangkat lain."

#### BOM1. Bahan baku habis untuk BOM
- **Skenario**: Penjualan produk F&B membutuhkan bahan yang stoknya kurang.
- **Ekspektasi**: Kebijakan jelas: default blokir, opsional izinkan minus dengan konfirmasi.
- **Handling**: Sistem menampilkan "Bahan habis: Susu (butuh 200 ml, sisa 50 ml)." Manager dapat mengizinkan (mutasi minus + audit) atau membatalkan item.

#### SUP1. Supplier kirim lebih/kurang dari PO
- **Skenario**: Barang diterima berbeda dari qty pesanan.
- **Ekspektasi**: PO tetap terlacak; stok hanya bertambah sesuai yang benar-benar diterima.
- **Handling**: Sistem menyimpan `qty_diterima` per item (boleh beda dari `qty_dipesan`), status PO menjadi `sebagian` bila kurang, dan menampilkan selisih "Dipesan 10, diterima 8." Harga beli memakai harga aktual nota supplier.

#### TZ1. Timezone WIB vs WITA
- **Skenario**: Transaksi dibuat di WIB, lalu dibuka/dilaporkan di perangkat WITA.
- **Ekspektasi**: Nilai waktu absolut sama; tampilan mengikuti timezone perangkat.
- **Handling**: Sistem menyimpan UTC; menampilkan sesuai zona perangkat (WITA = UTC+8). Laporan harian memakai zona toko yang disimpan di settings agar batas hari tidak bergeser.

## Aturan Bisnis

1. Simpan dulu transaksi yang sudah commit, baru cetak struk. Jangan pernah mencetak struk untuk transaksi yang belum tersimpan.
2. Untuk kejadian yang menyangkut uang, pilih *fail closed*: tandai `pending`, minta verifikasi manusia, jangan menebak lunas.
3. Setiap kegagalan yang melibatkan uang atau data kritis dicatat (audit log atau tabel status), termasuk nama pengguna.
4. Pesan error wajib Bahasa Indonesia, menyebut masalah + tindakan yang bisa dilakukan.
5. Retry otomatis maksimal 3× untuk operasi non-finansial (cetak, sync); operasi finansial tidak pernah retry otomatis.
6. Edge case baru yang ditemukan wajib ditambahkan ke dokumen ini dan diberi test.

## Contoh Kasus

**Kasus 1 — QRIS timeout saat pembayaran.**
Input: total Rp 45.000, QRIS ditampilkan, 60 detik tanpa respons.
Output: transaksi tetap `draft`, payment `pending`, pesan "Status pembayaran
belum diketahui…", kasir mengecek mutasi, menemukan dana masuk, lalu manager
menandai lunas dengan referensi bank → status `paid` + audit log.

**Kasus 2 — Daya mati saat transaksi.**
Input: kasir menekan "Bayar Tunai", tablet mati sebelum struk tercetak.
Output: setelah menyala, tidak ada transaksi setengah jadi; transaksi yang
belum commit hilang dengan aman (rollback), kasir mengulang transaksi; bila
commit sudah terjadi, transaksi muncul di riwayat dan struk dicetak ulang.

## Acceptance Criteria

- [ ] Setiap kasus di atas punya test otomatis atau test manual terdokumentasi.
- [ ] Kasus ⚠️ CRITICAL diuji dengan simulasi crash/korupsi, bukan hanya unit test.
- [ ] Tidak ada jalur kode yang mencetak struk sebelum transaksi commit.
- [ ] QRIS timeout tidak pernah menandai transaksi lunas otomatis.
- [ ] Semua pesan error yang tampil berbahasa Indonesia dan actionable.
- [ ] Refund tidak bisa melebihi qty terjual; stok kembali konsisten.
- [ ] Restore dari versi skema lebih baru ditolak tanpa menimpa data.
- [ ] Transaksi lama tidak berubah saat harga produk atau setting pajak diubah.
- [ ] Antrean cetak bertahan setelah aplikasi restart.

## Referensi

- 02-database.md — status, snapshot, audit_logs
- 03-auth-permissions-audit.md, 05-inventory-purchasing.md
- 06-sales-checkout.md, 07-transactions.md, 08-printing.md
- 11-shift-cash.md, 12-backup-restore.md
- 14-milestones.md
