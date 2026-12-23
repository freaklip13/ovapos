# 02 — Skema Database

## Tujuan

Menetapkan skema penyimpanan lokal (SQLite via Drift) sebagai *source of truth*
aplikasi kasir, sekaligus skema backend (MySQL via Laravel) untuk kebutuhan
cloud yang terbatas. Semua dokumen fitur (03–12) merujuk ke nama tabel dan
kolom di dokumen ini; perubahan skema hanya boleh lewat migrasi berversi.

## Ruang Lingkup

- Dibahas: tabel Drift v1, relasi utama, index wajib, strategi migrasi,
  tabel backend MySQL, strategi sync opsional.
- Tidak dibahas: query laporan (09), aturan bisnis per fitur (03–12),
  format struk (08), detail deploy cPanel (15).
- Backup dan restore file database dibahas di (12); dokumen ini hanya
  mendefinisikan tabel `backups`.

## Spesifikasi

### Prinsip Tipe Data
| Konsep | Tipe Drift | Aturan |
|---|---|---|
| Uang | `integer` | Rupiah penuh. JANGAN `real`/`double`. |
| Kuantitas | `integer` | Satuan terkecil produk (pcs, gram, ml). |
| Persentase | `integer` | Basis point: `1100` = 11,00%. |
| Waktu | `text` | ISO-8601 UTC, contoh `2026-12-23T03:15:00Z`. |
| Boolean | `integer` (0/1) | Drift `boolean`, disimpan 0/1. |
| Status/enum | `text` | Huruf kecil, dikunci dengan `check`. |
| JSON | `text` | Disimpan apa adanya, divalidasi di service. |

Konvensi kolom umum: `id TEXT PRIMARY KEY` (UUID v4 dibuat di perangkat agar tidak bentrok saat sync), `created_at TEXT NOT NULL`,
`updated_at TEXT NOT NULL`; `deleted_at TEXT NULL` pada tabel soft delete; `sync_status INTEGER NOT NULL DEFAULT 0` (0 = lokal, 1 = pending, 2 = tersinkron) pada tabel yang bisa di-sync. Foreign key aktif: `PRAGMA foreign_keys = ON`.

### ERD Ringkas
```
categories ──< products ──< product_variants
                 ├──< product_modifiers >── modifier_groups ──< modifiers · product_recipes (BOM) · combo_items >── product_combos
customers ──< transactions >── transaction_items ──< transaction_item_modifiers · customers >── customer_tiers · transactions ──< payments
users ──< shifts ──< transactions · users ──< audit_logs · shifts ──< cash_movements · suppliers ──< purchase_orders ──< purchase_order_items · products ──< stock_movements
```

### A. SQLite Mobile (Drift)
`schemaVersion = 1`. Nama tabel di bawah ditulis apa adanya; jangan pluralisasi
ulang. Semua uang `integer` Rupiah, semua waktu `text` UTC.

#### A.1 Identitas & Akses
**users** (soft delete; login PIN lokal)

| Kolom | Tipe | Null | Default | Constraint / Index |
|---|---|---|---|---|
| id | text | no | — | PK |
| nama | text | no | — | — |
| username | text | no | — | UNIQUE |
| pin_hash | text | no | — | Argon2/bcrypt di perangkat |
| role_id | text | no | — | FK → roles.id |
| is_active | integer | no | 1 | check (0,1) |
| last_login_at | text | yes | null | — |
| created_at/updated_at | text | no | — | — |
| deleted_at | text | yes | null | Index |

**roles**: `id` PK, `nama` text NOT NULL UNIQUE, `deskripsi` text, `is_system`
integer DEFAULT 0, `created_at`. Peran awal: owner, manager, kasir.

**permissions**: `id` PK, `role_id` text FK → roles, `code` text NOT NULL
(contoh `transaction.void`, `discount.above_limit`), `created_at`;
UNIQUE(`role_id`,`code`).

#### A.2 Master Produk & Meja
**products** (soft delete bila pernah terjual)

| Kolom | Tipe | Null | Default | Constraint / Index |
|---|---|---|---|---|
| id | text | no | — | PK |
| category_id | text | yes | null | FK → categories.id |
| nama | text | no | — | Index |
| sku | text | no | — | UNIQUE |
| barcode | text | yes | null | UNIQUE (partial: WHERE barcode IS NOT NULL) |
| deskripsi | text | yes | null | — |
| tipe | text | no | 'retail' | check ('retail','fnb','layanan','bahan') |
| satuan | text | no | 'pcs' | — |
| harga_jual | integer | no | 0 | check ≥ 0 |
| harga_modal | integer | no | 0 | HPP rata-rata, check ≥ 0 |
| track_stock | integer | no | 1 | check (0,1) |
| stok_minimum | integer | no | 0 | — |
| gambar_path | text | yes | null | Relatif ke direktori app |
| is_active | integer | no | 1 | Index |
| created_at/updated_at | text | no | — | — |
| deleted_at | text | yes | null | Index |

**product_variants**: `id` PK, `product_id` FK → products, `nama` (contoh
"Large"), `sku` UNIQUE, `barcode` UNIQUE nullable, `harga_jual` integer
nullable (override), `harga_modal` integer nullable, `is_active` integer
DEFAULT 1, `deleted_at`, timestamps.

**categories**: `id` PK, `nama` UNIQUE, `urutan` integer DEFAULT 0, `is_active`
integer DEFAULT 1, `deleted_at`, timestamps.

**modifiers**: `id` PK, `nama`, `harga_tambahan` integer DEFAULT 0,
`is_active` integer DEFAULT 1.

**modifier_groups**: `id` PK, `nama`, `is_required` integer DEFAULT 0,
`min_pilih` integer DEFAULT 0, `max_pilih` integer DEFAULT 1, `is_active`.

**product_modifiers**: `product_id` FK, `modifier_group_id` FK,
PRIMARY KEY(`product_id`,`modifier_group_id`).

**product_combos**: `id` PK, `product_id` FK (produk tipe combo),
`nama`, `harga` integer, `is_active`.

**combo_items**: `id` PK, `combo_id` FK → product_combos,
`product_id` FK, `variant_id` FK nullable, `qty` integer CHECK > 0.

**product_recipes** (BOM): `id` PK, `product_id` FK (item jadi),
`variant_id` FK nullable, `bahan_id` FK → products (tipe 'bahan'), `qty`
integer CHECK > 0, `satuan` text, `created_at`. UNIQUE(`product_id`,
`variant_id`,`bahan_id`).

**tables** (meja): `id` PK, `nama` UNIQUE, `area` text nullable, `kapasitas`
integer DEFAULT 0, `status` text DEFAULT 'kosong' check ('kosong','terisi',
'reserved'), `is_active` integer DEFAULT 1, timestamps.

#### A.3 Pelanggan & Supplier
**customers** (soft delete bila punya riwayat): `id` PK, `nama` NOT NULL,
`telepon`, `email`, `tier_id` FK → customer_tiers, `poin` integer DEFAULT 0,
`total_belanja` integer DEFAULT 0, `piutang` integer DEFAULT 0, `catatan`,
`deleted_at`, timestamps. **customer_tiers**: `id` PK, `nama` UNIQUE,
`min_total_belanja` integer, `diskon_persen` integer (basis point),
`poin_multiplier` integer DEFAULT 1. **suppliers**: `id` PK, `nama` NOT NULL,
`telepon`, `alamat`, `catatan`, `is_active` integer DEFAULT 1, `deleted_at`,
timestamps.

#### A.4 Transaksi (INTI)
**transactions** (TIDAK PERNAH hard delete; void/refund mengubah status)

| Kolom | Tipe | Null | Default | Constraint / Index |
|---|---|---|---|---|
| id | text | no | — | PK |
| nomor | text | no | — | UNIQUE per perangkat |
| kasir_id | text | no | — | FK → users.id, Index |
| shift_id | text | yes | null | FK → shifts.id |
| pelanggan_id | text | yes | null | FK → customers.id |
| tipe_order | text | no | 'retail' | check ('dine_in','take_away','delivery','retail') |
| meja_id | text | yes | null | FK → tables.id |
| sumber_order | text | no | 'pos' | check ('pos','online','gofood','grabfood','shopeefood'); Index |
| status | text | no | 'draft' | check ('draft','hold','paid','void','refund','partial_refund') |
| subtotal | integer | no | 0 | Σ item, snapshot |
| diskon_transaksi | integer | no | 0 | ≥ 0 |
| diskon_detail | text | yes | null | JSON [{tipe,label,nominal}] rincian diskon untuk struk |
| pajak | integer | no | 0 | Snapshot hasil hitung |
| service | integer | no | 0 | Service charge F&B |
| pembulatan | integer | no | 0 | Bisa negatif |
| total | integer | no | 0 | Total dibayar |
| dibayar | integer | no | 0 | Σ payments sukses |
| kembalian | integer | no | 0 | |
| metode_bayar | text | no | 'tunai' | check ('tunai','qris','kartu','piutang','campuran') |
| catatan | text | yes | null | |
| waktu_bayar | text | yes | null | UTC |
| created_at/updated_at | text | no | — | Index created_at |
| deleted_at | text | yes | null | Soft delete = arsip |

**transaction_items** (snapshot harga; harga produk boleh berubah nanti)

| Kolom | Tipe | Null | Default | Keterangan |
|---|---|---|---|---|
| id | text | no | — | PK |
| transaction_id | text | no | — | FK → transactions, ON DELETE RESTRICT |
| product_id | text | no | — | FK → products |
| variant_id | text | yes | null | FK → product_variants |
| variant_nama_snapshot | text | yes | null | Nama varian saat transaksi |
| nama_snapshot | text | no | — | Nama produk saat jual |
| sku_snapshot | text | yes | null | |
| qty | integer | no | 1 | CHECK > 0 |
| harga_jual | integer | no | — | Snapshot harga jual |
| harga_modal | integer | no | — | Snapshot HPP (untuk laba) |
| diskon_item | integer | no | 0 | |
| subtotal | integer | no | — | (harga_jual × qty) − diskon_item |
| qty_refund | integer | no | 0 | CHECK 0 ≤ qty_refund ≤ qty |
| catatan | text | yes | null | |

Index: (`transaction_id`), (`product_id`).

**transaction_item_modifiers**: `id` PK, `transaction_item_id` FK,
`modifier_id` FK nullable (null bila modifier dihapus), `nama_snapshot`,
`harga_snapshot` integer.

**payments**: `id` PK, `transaction_id` FK, `metode` text check
('tunai','qris','kartu','piutang'), `jumlah` integer CHECK > 0, `referensi`
text nullable (approval code/order id QRIS), `status` text DEFAULT 'sukses'
check ('pending','sukses','gagal','refund'), `waktu` text UTC, `created_at`.
Index (`transaction_id`), (`status`).

**refunds** (per kejadian refund): `id` PK, `transaction_id` FK, `nomor`
UNIQUE, `total_refund` integer, `metode` check ('tunai','qris','transfer'),
`terima_barang` integer (0/1), `detail` text JSON [{transaction_item_id,qty,harga_modal}]
(`harga_modal` = snapshot `transaction_items.harga_modal`, BUKAN `products.harga_modal`),
`alasan` text, `user_id` FK, `created_at`. Index (`transaction_id`).

**discounts**: `id` PK, `nama`, `tipe` check ('persen','nominal'), `nilai`
integer (persen = basis point), `max_diskon` integer nullable, `min_belanja`
integer DEFAULT 0, `butuh_pin_di_atas` integer DEFAULT 0, `is_active`,
`mulai_at`/`selesai_at` nullable, timestamps.

**vouchers**: `id` PK, `kode` UNIQUE, `discount_id` FK, `kuota` integer
nullable, `terpakai` integer DEFAULT 0, `maks_per_pelanggan` integer DEFAULT 1,
`mulai_at`/`selesai_at`, `is_active`.

**taxes**: `id` PK, `nama`, `persen` integer (basis point), `tipe` check
('inclusive','exclusive'), `is_default` integer DEFAULT 0, `is_active`.

#### A.5 Stok & Pembelian
**stock_movements** (append-only, tidak boleh di-update/delete)

| Kolom | Tipe | Null | Default | Keterangan |
|---|---|---|---|---|
| id | text | no | — | PK |
| product_id | text | no | — | FK → products, Index |
| variant_id | text | yes | null | |
| tipe | text | no | — | check ('penjualan','pembelian','opname','penyesuaian','retur_pelanggan','retur_supplier','void','bahan_baku_terpakai') |
| qty | integer | no | — | Bertanda: + masuk, − keluar |
| qty_sebelum | integer | no | — | Stok sebelum mutasi |
| qty_sesudah | integer | no | — | Stok setelah mutasi |
| referensi_tipe | text | yes | null | 'transaction', 'purchase_order', … |
| referensi_id | text | yes | null | |
| user_id | text | yes | null | FK → users |
| catatan | text | yes | null | |
| created_at | text | no | — | Index (product_id, created_at) |

**purchase_orders**: `id` PK, `nomor` UNIQUE, `supplier_id` FK, `status`
check ('draft','dikirim','sebagian','selesai','batal'), `total` integer,
`tanggal` text UTC, `catatan`, `user_id` FK, `deleted_at`, timestamps.

**purchase_order_items**: `id` PK, `purchase_order_id` FK, `product_id` FK,
`qty_dipesan` integer, `qty_diterima` integer DEFAULT 0, `harga_beli` integer,
`subtotal` integer.

#### A.6 Shift & Kas
**shifts**: `id` PK, `kasir_id` FK → users, `dibuka_at` text, `ditutup_at` text
nullable, `kas_awal` integer, `total_penjualan_tunai` integer DEFAULT 0,
`kas_sistem` integer DEFAULT 0, `kas_akhir` integer nullable, `selisih`
integer nullable, `status` check ('open','closed'), `catatan`. Index
(`kasir_id`,`status`).

**cash_movements**: `id` PK, `shift_id` FK, `tipe` check ('masuk','keluar',
'penjualan_tunai','refund','setor'), `jumlah` integer CHECK > 0, `catatan`,
`user_id` FK, `created_at`.

#### A.7 Sistem
**audit_logs** (append-only): `id` PK, `user_id` FK nullable, `aksi` text
(contoh `transaction.void`), `entitas` text, `entitas_id` text, `data_sebelum`
text JSON nullable, `data_sesudah` text JSON nullable, `reason` text nullable,
`perangkat` text, `created_at` (Index).

**settings**: `key` text PK, `value` text JSON, `updated_at`.

**backups**: `id` PK, `path` text, `ukuran_bytes` integer, `schema_version`
integer, `checksum` text (SHA-256), `jenis` check ('lokal','drive'),
`status` check ('sukses','gagal'), `created_at`.

**sync_queue**: `id` PK, `entitas` text, `entitas_id` text, `operasi` check
('upsert','delete'), `payload` text JSON, `idempotency_key` text UNIQUE,
`status` check ('pending','sent','acked','failed') DEFAULT 'pending',
`retry_count` integer DEFAULT 0, `last_error` text nullable, `created_at`,
`sent_at` nullable. Index (`status`,`created_at`).

**print_jobs** (antrean cetak persisten, dirujuk 08): `id` PK, `tipe` check
('struk','struk_void','kitchen','rekap_shift','test'), `referensi_id` text
nullable (FK logis transactions/shifts), `printer_tujuan` text nullable
('pelanggan'/'dapur'), `payload` text JSON, `status` check ('pending',
'printing','printed','failed','skipped') DEFAULT 'pending', `percobaan`
integer DEFAULT 0 (maks 3), `error_terakhir` text nullable, `dibuat_at` text,
`selesai_at` text nullable. Index (`status`,`dibuat_at`) untuk FIFO; job
`printed` > 7 hari dihapus saat backup harian.

### B. MySQL Backend (Laravel Migrations)
Semua PK `CHAR(36)` UUID, `created_at`/`updated_at` `TIMESTAMP` UTC
(konfigurasi Laravel `app.timezone = UTC`). Uang `BIGINT`.

| Tabel | Klasifikasi | Kolom inti | Catatan |
|---|---|---|---|
| users | mirror (subset) | id, nama, username UNIQUE, email UNIQUE, password_hash, role, is_active, last_login_at | Sumber auth API; PIN tetap lokal |
| personal_access_tokens | backend-only | dikelola Sanctum | Untuk token device |
| devices | backend-only | id, device_uuid UNIQUE, user_id FK, nama, platform, app_version, last_seen_at, is_active, revoked_at | Device management |
| backups | mirror (metadata) | id, user_id, device_uuid, file_path, ukuran_bytes, schema_version, checksum, status, created_at | File di cloud storage |
| qris_transactions | backend-only | id, local_transaction_id, order_id UNIQUE, nominal BIGINT, status, qr_string, paid_at, raw_payload JSON | QRIS dinamis |
| webhooks | backend-only | id, provider, event, payload JSON, signature, status, received_at, processed_at | Order online |
| audit_logs | mirror (opsional) | id, user_id, aksi, entitas, entitas_id, data JSON, perangkat, created_at | Push dari device bila online |

Pembagian kepemilikan data: **mobile-only** = seluruh data operasional kasir (produk, transaksi, stok, PO, shift, kas, diskon, voucher, pajak, setting); **backend-only** = `devices`, `qris_transactions`, `webhooks`,
`personal_access_tokens`; **mirror** = `users` (subset identitas), `backups`
(metadata file cloud), `audit_logs` (opsional, pengawasan owner).

### Strategi Migrasi (Drift)
- Versi awal: `schemaVersion = 1`. Versi naik **1** setiap ada perubahan tabel, kolom, index, atau constraint.
- JANGAN mengubah langkah migrasi lama; tambah langkah baru `m.from == N && m.to == N+1`.
- Wajib backup otomatis sebelum migrasi; jika gagal, tampilkan error dan jangan hapus database lama. Uji migrasi dari fixture database versi lama.

Contoh migrasi 1 → 2 (tambah kolom, index, tabel):

```sql
ALTER TABLE transactions ADD COLUMN catatan_void TEXT;
CREATE INDEX idx_transactions_status ON transactions(status);
CREATE TABLE voucher_usages (
  id TEXT PRIMARY KEY, voucher_id TEXT REFERENCES vouchers(id),
  transaction_id TEXT REFERENCES transactions(id), pelanggan_id TEXT,
  created_at TEXT NOT NULL, UNIQUE(voucher_id, transaction_id));
```

Jika ada perubahan yang tidak aman (`drop column`, ubah tipe): buat tabel
baru, salin data, hapus tabel lama, rename — semua dalam satu transaksi.

### Strategi Sync (Opsional, Manual)
- Arah default **push**: perangkat → backend. Pull hanya untuk master data
  (products, customers, users) bila fitur cloud diaktifkan.
- Setiap perubahan yang ingin di-sync menulis 1 baris `sync_queue` dalam
  transaksi DB yang sama dengan perubahan datanya.
- `idempotency_key` = `device_id:entitas:entitas_id:updated_at`; backend
  menolak duplikat dengan key sama (response sukses, tanpa insert ulang).
- Format payload: `{"idempotency_key":"dev-8f2a:transactions:7c1e:20261223T031500Z","device_id":"dev-8f2a","entitas":"transactions","operasi":"upsert","schema_version":1,"payload":{"id":"7c1e...","total":45000},"created_at":"2026-12-23T03:15:00Z"}`
- Urutan proses: `pending` → `sent` → `acked` (purge) atau `failed`
  (retry dengan backoff, `retry_count` +1).
- Konflik: transaksi append-only (menang perangkat); master data memakai
  "server menang" dan dicatat di audit log.

### Index Wajib
```sql
CREATE INDEX idx_products_nama ON products(nama);
CREATE INDEX idx_products_sku ON products(sku);
CREATE INDEX idx_products_barcode ON products(barcode) WHERE barcode IS NOT NULL;
CREATE INDEX idx_transactions_created_at ON transactions(created_at);
CREATE INDEX idx_transactions_kasir ON transactions(kasir_id);
CREATE INDEX idx_transactions_sumber ON transactions(sumber_order);
CREATE INDEX idx_transactions_metode ON transactions(metode_bayar);
CREATE INDEX idx_stock_movements_product ON stock_movements(product_id, created_at);
CREATE INDEX idx_sync_queue_status ON sync_queue(status, created_at);
```

## Aturan Bisnis

1. JANGAN hard delete transaksi, item transaksi, payment, atau mutasi stok.
   Gunakan `deleted_at`/status `void` dan catat di `audit_logs`.
2. `transaction_items` menyimpan snapshot `harga_jual` dan `harga_modal` saat
   transaksi. Perubahan harga produk setelahnya TIDAK boleh mengubah baris ini.
3. `transactions` menyimpan semua total hasil hitung (`subtotal`,
   `diskon_transaksi`, `pajak`, `service`, `pembulatan`, `total`). UI dan
   laporan membaca kolom ini, bukan menghitung ulang.
4. Semua penulisan multi-tabel (transaksi + item + payment + mutasi stok +
   audit) dalam SATU transaksi DB. Gagal sebagian = rollback penuh.
5. `stock_movements` append-only; koreksi dilakukan dengan mutasi baru
   (`adjustment`), bukan update baris lama.
6. Stok produk dihitung dari mutasi (atau kolom cache `stok` yang
   direkonsiliasi), tetapi `stock_movements` tetap sumber kebenaran.
7. Harga jual dan HPP disimpan per satuan terkecil; pembulatan hanya di
   level total transaksi.
8. `deleted_at` pada `products` hanya boleh diisi bila produk pernah
   terjual; produk tanpa riwayat boleh dihapus permanen.

## Contoh Kasus

**Kasus 1 — Transaksi tunai dengan 2 item dan 1 modifier.**
Input: 2× Kopi Susu (Rp 18.000, modal Rp 7.000) + Extra Shot (Rp 5.000),
1× Croissant (Rp 22.000), pajak 11% exclusive, bayar Rp 100.000.
Output: 1 baris `transactions` (subtotal 63.000, pajak 6.930, total 69.930,
dibayar 100.000, kembalian 30.070), 2 `transaction_items` (snapshot harga,
`variant_nama_snapshot` null), 1 `transaction_item_modifiers`, 1 `payments`
(tunai), 3 `stock_movements` (2 penjualan + 1 BOM bila ada resep), 0 audit log.

**Kasus 2 — Harga produk berubah setelah transaksi.**
Input: transaksi kemarin menjual Kopi Rp 18.000; hari ini harga naik ke
Rp 20.000. Output: baris `transaction_items.harga_jual` tetap 18.000;
laporan kemarin tidak berubah; produk baru dipakai untuk transaksi baru.

## Acceptance Criteria

- [ ] Semua kolom uang bertipe `integer`; tidak ada `real`/`double` untuk uang.
- [ ] Semua waktu disimpan UTC berformat ISO-8601.
- [ ] Setiap tabel soft-delete memiliki `deleted_at` dan index-nya.
- [ ] `transaction_items` memiliki `harga_jual` dan `harga_modal` snapshot.
- [ ] `audit_logs` memiliki kolom `reason`; `transaction_items` memiliki `variant_nama_snapshot`.
- [ ] `transactions` memiliki `diskon_detail` (JSON) untuk breakdown diskon.
- [ ] Tabel `print_jobs` ada dengan index (status, dibuat_at).
- [ ] Tabel `refunds` menyimpan `terima_barang` dan detail item refund.
- [ ] `transactions` menyimpan seluruh komponen total, bukan hanya `total`.
- [ ] Tidak ada jalur kode yang melakukan hard delete transaksi.
- [ ] Index wajib di atas ada di migrasi v1.
- [ ] Migrasi 1→2 dapat dijalankan pada fixture DB v1 tanpa kehilangan data.
- [ ] `sync_queue.idempotency_key` UNIQUE dan dites untuk pengiriman ganda.
- [ ] `PRAGMA foreign_keys = ON` aktif saat koneksi dibuka.
- [ ] Tabel backend dipisahkan jelas: mobile-only, backend-only, mirror.

## Referensi

- 00-README.md — konvensi wajib
- 01-tech-architecture.md — stack, offline-first
- 03-auth-permissions-audit.md — aturan audit log
- 05-inventory-purchasing.md — mutasi stok & PO
- 06-sales-checkout.md, 07-transactions.md
- 12-backup-restore.md — format file backup
- 13-edge-cases.md, 14-milestones.md
