# 11 — Shift & Kas

## Tujuan

Mendefinisikan siklus shift kasir, pengelolaan kas fisik (drawer), cash in/out,
perhitungan selisih, rekap shift, laporan kas, audit, dan edge case-nya. Shift
adalah wadah akuntabilitas uang tunai selama satu periode kerja.

## Ruang Lingkup

- Dibahas: buka/tutup shift, kas awal/akhir, cash movement, cash drawer,
  rekap, laporan, audit, edge case, backup opsional.
- Tidak dibahas: checkout (06), void/refund (07), laporan umum (09),
  pengaturan printer (08), permission detail (03).

## Spesifikasi

### Konsep & Kepemilikan

- **Satu shift aktif per perangkat (device)**, bukan per kasir, karena satu
  tablet mengendalikan satu drawer/kas fisik.
- `shifts.kasir_id` = pengguna yang membuka shift dan bertanggung jawab.
- Semua transaksi yang dibuat selama shift aktif menyimpan `shift_id`.
- Ganti kasir di perangkat yang sama WAJIB menutup shift aktif terlebih
  dahulu (03).
- Satu kasir hanya boleh punya satu shift `open` di satu perangkat.
- Aturan 1 shift aktif per perangkat (bukan per kasir): pada satu tablet hanya
  ada 1 drawer fisik, sehingga shift melekat ke perangkat. Ganti kasir di
  tablet yang sama = tutup shift lalu buka shift baru.

### Buka Shift

Prasyarat: tidak ada shift `open` di perangkat; user login aktif; permission
`shift.open` (tabel `shifts`, `cash_movements` di 02).

Field: kasir (default & wajib user yang login), kas awal (integer ≥ 0, input
uang fisik di drawer), catatan opsional. Tombol cepat pecahan uang (100.000,
50.000, 20.000, dst.) membantu hitung fisik.

Validasi:

- Bila shift aktif sudah ada: "Masih ada shift aktif. Tutup shift terlebih
  dahulu." (tidak boleh membuka shift kedua).
- Kas awal ≥ 0; tidak ada batas atas.
- Setelah simpan: `shifts.status = open`, `dibuka_at` UTC, audit
  `shift.open`.

Manager tidak boleh membuka shift atas nama kasir lain; akuntabilitas tetap
pada user yang login.

### Tutup Shift

Hak: kasir pemilik shift, atau manager/owner dengan PIN (tabel `shifts` di 02).

Data yang dihitung sistem:

| Komponen | Rumus |
|---|---|
| Tunai masuk | Σ `payments.jumlah` metode tunai, status `sukses`, transaksi efektif shift ini |
| Refund tunai | Σ `payments.jumlah` status `refund`, metode tunai |
| Cash in | Σ `cash_movements` kategori arah masuk |
| Cash out | Σ `cash_movements` kategori arah keluar |
| Kas sistem | kas_awal + tunai masuk + cash in − cash out − refund tunai |
| Kas fisik | Input kasir (hitung drawer) |
| Selisih | kas fisik − kas sistem |

Transaksi efektif = `paid`/`partial_refund`, bukan `void`, bukan arsip. Void
dan hapus otomatis mengeluarkan transaksi dari tunai masuk. Refund non-tunai
tidak memengaruhi kas fisik.

Alur:

1. Tampilkan ringkasan sistem (tanpa kas fisik).
2. Kasir menghitung drawer dan memasukkan kas fisik (dengan bantuan pecahan).
3. Tampilkan selisih.
4. Bila selisih ≠ 0: catatan wajib (10–200 karakter).
5. Bila selisih < 0 atau |selisih| > `shift.selisih_threshold` (default
   Rp 50.000): PIN manager wajib.
6. Konfirmasi → simpan `ditutup_at`, `kas_sistem`, `kas_akhir`, `selisih`,
   `status = closed` + audit, dalam 1 transaksi DB.
7. Tawarkan cetak rekap.

Shift yang sudah ditutup tidak dapat dibuka kembali; koreksi hanya via audit
dan shift baru. Tutup shift diblokir bila masih ada bill split berstatus
`draft`; hold order dipindahkan ke shift berikutnya dengan peringatan.

### Cash In / Out

| Kategori | Arah | Tipe DB | Contoh |
|---|---|---|---|
| Tambah modal | Masuk | `masuk` | Menambah uang kecil |
| Pengembalian kas | Masuk | `masuk` | Sisa kasbon kembali |
| Ambil setoran | Keluar | `setor` | Setor ke bank/owner |
| Belanja operasional | Keluar | `keluar` | Beli gas, es, plastik |
| Kasbon | Keluar | `keluar` | Pinjam kas |
| Lain-lain | Masuk/Keluar | `masuk`/`keluar` | Wajib catatan |

Field: `shift_id`, kategori, nominal (integer > 0), catatan (wajib, 5–200),
user, waktu. Cash in/out memengaruhi kas sistem dan kas akhir.

Validasi: cash out tidak boleh melebihi kas sistem saat itu (kecuali manager
menyetujui dengan PIN dan catatan); cash out > Rp 500.000 butuh PIN manager.
Semua cash movement masuk audit log.

### Cash Drawer

- Buka drawer otomatis saat pembayaran tunai sukses (setelah payment
  tersimpan), melalui perintah ESC/POS ke printer: `ESC p 0 25 250`.
- Toggle `payment.cash_drawer_auto` (10).
- Tombol manual "Buka Drawer" (permission `cash.movement`) untuk keperluan
  non-transaksi; dicatat audit.
- Tombol "Test Drawer" di pengaturan printer.
- Bila printer terputus: drawer tidak terbuka; tampilkan "Buka drawer manual
  (kunci/ tombol)".
- Pembayaran non-tunai tidak membuka drawer otomatis.

### Rekap Shift

Ditampilkan di layar dan dapat dicetak (printer struk):

```
          REKAP SHIFT
Shift: SH-20261223-01
Kasir: Budi
Buka                23/12 08:00
Tutup               23/12 17:00
--------------------------------
Kas awal                 500.000
Tunai                  1.250.000
Non-tunai                800.000
Transaksi                     42
Cash in                  100.000
Cash out                -150.000
Refund tunai             -20.000
--------------------------------
Kas sistem             1.680.000
Kas fisik              1.675.000
Selisih                   -5.000
Catatan: kurang 5rb
--------------------------------
Tanda tangan kasir:
Tanda tangan manager:
```

Rekap juga memuat jumlah transaksi void/refund dan total omzet (definisi 09)
sebagai informasi tambahan.

### Laporan Kas / Shift

- **Per shift**: kolom shift, kasir, buka, tutup, kas awal, tunai, non-tunai,
  cash in, cash out, refund, kas sistem, kas fisik, selisih.
- **Per periode**: agregasi semua shift, total selisih, jumlah shift.
- **Rekap semua shift**: filter tanggal, kasir, status; export XLSX/PDF
  sesuai format 09.
- Hanya manager/owner (`report.sales`).

### Audit

Wajib dicatat: `shift.open`, `shift.close`, `cash.in`, `cash.out`,
`shift.koreksi_selisih`, `drawer.open.manual`. Isi: user, approver (bila ada),
sebelum/sesudah, alasan, perangkat, waktu.

### Edge Cases

Rujuk 13 PW1 (mati mendadak saat transaksi) dan TZ1 (timezone).

| Skenario | Perilaku |
|---|---|
| Ganti kasir saat shift aktif | Diblokir; minta tutup shift dahulu |
| Aplikasi crash saat shift aktif | Shift tetap `open` setelah restart; kas sistem dihitung ulang dari data; lanjutkan atau tutup |
| Transaksi di-void | Tidak masuk tunai masuk/omzet; jika tunai, kas sistem berkurang otomatis |
| Refund tunai | Mengurangi kas sistem dan kas fisik yang diharapkan |
| Refund non-tunai | Tidak memengaruhi kas fisik |
| Cash out > kas sistem | Ditolak kecuali PIN manager + catatan |
| Shift tanpa transaksi | Boleh ditutup; selisih dihitung dari kas awal vs fisik |
| Restore backup saat shift aktif | Peringatkan; shift dari backup menggantikan status lokal setelah konfirmasi owner |
| Printer mati | Drawer tidak terbuka; kasir membuka manual, dicatat bila perlu |
| Shift melewati tengah malam | Tetap satu shift sampai ditutup; laporan per tanggal transaksi, rekap per shift |

### Backend Sync (Opsional)

| Method | Endpoint | Fungsi |
|---|---|---|
| POST | /api/v1/shifts/batch | Push rekap shift (idempotent per id) |
| POST | /api/v1/cash-movements/batch | Push cash movement |
| GET | /api/v1/shifts | Tarik data untuk admin web |

Manual dan hanya saat online; backend bukan sumber kebenaran kas.

## Aturan Bisnis

1. Kas selalu integer Rupiah; selisih = fisik − sistem, bukan sebaliknya.
2. Satu shift aktif per perangkat; shift yang ditutup tidak dapat dibuka ulang.
3. Kas sistem hanya dari data tersimpan (payments, cash movements), bukan input manual.
4. Void/arsip mengeluarkan transaksi; refund tunai mengurangi.
5. Selisih ≠ 0 wajib catatan; selisih besar/negatif wajib PIN manager.
6. Cash out tidak boleh membuat kas sistem negatif tanpa approval.
7. Semua aksi shift/kas masuk audit log.
8. Drawer otomatis hanya untuk pembayaran tunai.

## Contoh Kasus

**Kasus 1 — Tutup shift dengan selisih.**
Input: kas awal 500.000, tunai masuk 1.250.000, cash in 100.000, cash out
150.000, refund tunai 20.000, kas fisik 1.675.000.
Output: kas sistem 1.680.000; selisih −5.000; catatan wajib; PIN manager
diminta (selisih negatif); shift ditutup dan rekap dicetak.

**Kasus 2 — Void transaksi tunai.**
Input: transaksi tunai Rp 58.000 di-void. Output: tunai masuk berkurang
58.000, kas sistem turun, transaksi berstatus void; tidak ada perubahan pada
drawer fisik sampai kasir menghitung ulang.

**Kasus 3 — Ganti kasir.**
Input: kasir B login saat shift kasir A aktif. Output: "Tutup shift kasir A
terlebih dahulu."; setelah A menutup shift, B dapat membuka shift baru.

## Acceptance Criteria

- [ ] Hanya satu shift aktif per perangkat, ditegakkan DB + service.
- [ ] Kas sistem dihitung sesuai rumus dan cocok dengan rekap.
- [ ] Selisih = fisik − sistem; catatan wajib bila ≠ 0.
- [ ] PIN manager diminta untuk selisih negatif atau di atas threshold.
- [ ] Cash in/out mengubah kas sistem dan tercatat audit.
- [ ] Cash out melebihi kas sistem ditolak tanpa approval.
- [ ] Drawer terbuka otomatis hanya saat pembayaran tunai (bila toggle aktif).
- [ ] Rekap shift dapat dilihat dan dicetak.
- [ ] Laporan per shift/periode dapat diexport XLSX/PDF.
- [ ] Void dan refund tunai tercermin di tunai/kas sistem.
- [ ] Crash/restart tidak menghilangkan shift aktif.

## Referensi

- 02-database.md, 03-auth-permissions-audit.md
- 06-sales-checkout.md, 07-transactions.md
- 08-printing.md, 09-reports-dashboard.md, 10-settings.md
- 13-edge-cases.md, 14-milestones.md
