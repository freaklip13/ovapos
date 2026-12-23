-- ============================================================
-- OvaPOS — Drift/SQLite schema v1 (referensi DDL)
-- Sumber: docs/02-database.md (schemaVersion = 1)
-- Catatan:
--   * Semua uang INTEGER Rupiah, semua waktu TEXT ISO-8601 UTC.
--   * Saldo stok bersumber dari stock_movements (append-only).
--   * Beberapa nilai enum diperluas mengikuti 06/07/10 (transfer,
--     online, platform marketplace) dan didokumentasikan di komentar.
--   * File ini referensi implementasi Drift, bukan migration Drift final.
-- ============================================================

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
PRAGMA user_version = 1;

-- ------------------------------------------------------------
-- 1. Identitas & akses
-- ------------------------------------------------------------

CREATE TABLE roles (
    id          TEXT PRIMARY KEY,
    nama        TEXT NOT NULL UNIQUE,
    deskripsi   TEXT,
    is_system   INTEGER NOT NULL DEFAULT 0 CHECK (is_system IN (0, 1)),
    created_at  TEXT NOT NULL,
    updated_at  TEXT NOT NULL
);

CREATE TABLE users (
    id            TEXT PRIMARY KEY,
    nama          TEXT NOT NULL,
    username      TEXT NOT NULL UNIQUE,
    pin_hash      TEXT NOT NULL,
    role_id       TEXT NOT NULL REFERENCES roles (id),
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    last_login_at TEXT,
    deleted_at    TEXT,
    sync_status   INTEGER NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2)),
    created_at    TEXT NOT NULL,
    updated_at    TEXT NOT NULL
);

CREATE TABLE permissions (
    id         TEXT PRIMARY KEY,
    role_id    TEXT NOT NULL REFERENCES roles (id) ON DELETE CASCADE,
    code       TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE (role_id, code)
);

-- ------------------------------------------------------------
-- 2. Master data
-- ------------------------------------------------------------

CREATE TABLE categories (
    id          TEXT PRIMARY KEY,
    nama        TEXT NOT NULL UNIQUE,
    urutan      INTEGER NOT NULL DEFAULT 0 CHECK (urutan >= 0),
    warna_label TEXT,
    is_active   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    deleted_at  TEXT,
    created_at  TEXT NOT NULL,
    updated_at  TEXT NOT NULL
);

CREATE TABLE products (
    id            TEXT PRIMARY KEY,
    category_id   TEXT REFERENCES categories (id),
    nama          TEXT NOT NULL,
    sku           TEXT NOT NULL UNIQUE,
    barcode       TEXT,
    deskripsi     TEXT,
    tipe          TEXT NOT NULL DEFAULT 'retail'
                  CHECK (tipe IN ('retail', 'fnb', 'layanan', 'bahan')),
    satuan        TEXT NOT NULL DEFAULT 'pcs',
    harga_jual    INTEGER NOT NULL DEFAULT 0 CHECK (harga_jual >= 0),
    harga_modal   INTEGER NOT NULL DEFAULT 0 CHECK (harga_modal >= 0),
    track_stock   INTEGER NOT NULL DEFAULT 1 CHECK (track_stock IN (0, 1)),
    stok_minimum  INTEGER NOT NULL DEFAULT 0 CHECK (stok_minimum >= 0),
    gambar_path   TEXT,
    is_active     INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    is_bahan_baku INTEGER NOT NULL DEFAULT 0 CHECK (is_bahan_baku IN (0, 1)),
    deleted_at    TEXT,
    sync_status   INTEGER NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2)),
    created_at    TEXT NOT NULL,
    updated_at    TEXT NOT NULL
);

CREATE TABLE product_variants (
    id          TEXT PRIMARY KEY,
    product_id  TEXT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
    nama        TEXT NOT NULL,
    sku         TEXT NOT NULL UNIQUE,
    barcode     TEXT,
    harga_jual  INTEGER CHECK (harga_jual IS NULL OR harga_jual >= 0),
    harga_modal INTEGER CHECK (harga_modal IS NULL OR harga_modal >= 0),
    is_active   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    deleted_at  TEXT,
    created_at  TEXT NOT NULL,
    updated_at  TEXT NOT NULL,
    UNIQUE (product_id, nama)
);

CREATE TABLE modifiers (
    id             TEXT PRIMARY KEY,
    nama           TEXT NOT NULL,
    harga_tambahan INTEGER NOT NULL DEFAULT 0 CHECK (harga_tambahan >= 0),
    is_active      INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at     TEXT NOT NULL,
    updated_at     TEXT NOT NULL
);

CREATE TABLE modifier_groups (
    id          TEXT PRIMARY KEY,
    nama        TEXT NOT NULL,
    is_required INTEGER NOT NULL DEFAULT 0 CHECK (is_required IN (0, 1)),
    min_pilih   INTEGER NOT NULL DEFAULT 0 CHECK (min_pilih >= 0),
    max_pilih   INTEGER NOT NULL DEFAULT 1 CHECK (max_pilih >= 1),
    is_active   INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at  TEXT NOT NULL,
    updated_at  TEXT NOT NULL,
    CHECK (min_pilih <= max_pilih)
);

CREATE TABLE product_modifiers (
    product_id        TEXT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
    modifier_group_id TEXT NOT NULL REFERENCES modifier_groups (id) ON DELETE CASCADE,
    PRIMARY KEY (product_id, modifier_group_id)
);

CREATE TABLE product_combos (
    id         TEXT PRIMARY KEY,
    product_id TEXT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
    nama       TEXT NOT NULL,
    harga      INTEGER NOT NULL DEFAULT 0 CHECK (harga >= 0),
    is_active  INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE combo_items (
    id         TEXT PRIMARY KEY,
    combo_id   TEXT NOT NULL REFERENCES product_combos (id) ON DELETE CASCADE,
    product_id TEXT NOT NULL REFERENCES products (id),
    variant_id TEXT REFERENCES product_variants (id),
    qty        INTEGER NOT NULL DEFAULT 1 CHECK (qty > 0)
);

CREATE TABLE product_recipes (
    id         TEXT PRIMARY KEY,
    product_id TEXT NOT NULL REFERENCES products (id) ON DELETE CASCADE,
    variant_id TEXT REFERENCES product_variants (id),
    bahan_id   TEXT NOT NULL REFERENCES products (id),
    qty        INTEGER NOT NULL CHECK (qty > 0),
    satuan     TEXT NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE (product_id, variant_id, bahan_id)
);

CREATE TABLE customer_tiers (
    id                TEXT PRIMARY KEY,
    nama              TEXT NOT NULL UNIQUE,
    min_total_belanja INTEGER NOT NULL DEFAULT 0 CHECK (min_total_belanja >= 0),
    diskon_persen     INTEGER NOT NULL DEFAULT 0 CHECK (diskon_persen BETWEEN 0 AND 10000),
    poin_multiplier   INTEGER NOT NULL DEFAULT 1 CHECK (poin_multiplier >= 1),
    created_at        TEXT NOT NULL,
    updated_at        TEXT NOT NULL
);

CREATE TABLE customers (
    id            TEXT PRIMARY KEY,
    nama          TEXT NOT NULL,
    telepon       TEXT UNIQUE,
    email         TEXT,
    tier_id       TEXT REFERENCES customer_tiers (id),
    poin          INTEGER NOT NULL DEFAULT 0 CHECK (poin >= 0),
    total_belanja INTEGER NOT NULL DEFAULT 0 CHECK (total_belanja >= 0),
    piutang       INTEGER NOT NULL DEFAULT 0,
    catatan       TEXT,
    deleted_at    TEXT,
    sync_status   INTEGER NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2)),
    created_at    TEXT NOT NULL,
    updated_at    TEXT NOT NULL
);

CREATE TABLE suppliers (
    id         TEXT PRIMARY KEY,
    nama       TEXT NOT NULL UNIQUE COLLATE NOCASE,
    telepon    TEXT,
    alamat     TEXT,
    catatan    TEXT,
    is_active  INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    deleted_at TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE TABLE tables (
    id         TEXT PRIMARY KEY,
    nama       TEXT NOT NULL UNIQUE,
    area       TEXT,
    kapasitas  INTEGER NOT NULL DEFAULT 0 CHECK (kapasitas >= 0),
    status     TEXT NOT NULL DEFAULT 'kosong'
               CHECK (status IN ('kosong', 'terisi', 'reserved')),
    is_active  INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

-- ------------------------------------------------------------
-- 3. Shift & transaksi
-- ------------------------------------------------------------

CREATE TABLE shifts (
    id                    TEXT PRIMARY KEY,
    kasir_id              TEXT NOT NULL REFERENCES users (id),
    dibuka_at             TEXT NOT NULL,
    ditutup_at            TEXT,
    kas_awal              INTEGER NOT NULL DEFAULT 0 CHECK (kas_awal >= 0),
    total_penjualan_tunai INTEGER NOT NULL DEFAULT 0,
    kas_sistem            INTEGER,
    kas_akhir             INTEGER,
    selisih               INTEGER,
    status                TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed')),
    catatan               TEXT,
    created_at            TEXT NOT NULL,
    updated_at            TEXT NOT NULL
);

CREATE TABLE transactions (
    id                TEXT PRIMARY KEY,
    nomor             TEXT NOT NULL UNIQUE,
    kasir_id          TEXT NOT NULL REFERENCES users (id),
    shift_id          TEXT REFERENCES shifts (id),
    pelanggan_id      TEXT REFERENCES customers (id),
    tipe_order        TEXT NOT NULL DEFAULT 'retail'
                      CHECK (tipe_order IN ('dine_in', 'take_away', 'delivery', 'retail')),
    meja_id           TEXT REFERENCES tables (id),
    sumber_order      TEXT NOT NULL DEFAULT 'pos'
                      CHECK (sumber_order IN ('pos', 'online', 'gofood', 'grabfood', 'shopeefood')),
    status            TEXT NOT NULL DEFAULT 'draft'
                      CHECK (status IN ('draft', 'hold', 'paid', 'void', 'refund', 'partial_refund')),
    subtotal          INTEGER NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
    diskon_transaksi  INTEGER NOT NULL DEFAULT 0 CHECK (diskon_transaksi >= 0),
    diskon_detail     TEXT,
    pajak             INTEGER NOT NULL DEFAULT 0 CHECK (pajak >= 0),
    service           INTEGER NOT NULL DEFAULT 0 CHECK (service >= 0),
    pembulatan        INTEGER NOT NULL DEFAULT 0,
    total             INTEGER NOT NULL DEFAULT 0 CHECK (total >= 0),
    dibayar           INTEGER NOT NULL DEFAULT 0 CHECK (dibayar >= 0),
    kembalian         INTEGER NOT NULL DEFAULT 0 CHECK (kembalian >= 0),
    metode_bayar      TEXT NOT NULL DEFAULT 'tunai'
                      CHECK (metode_bayar IN ('tunai', 'qris', 'transfer', 'kartu',
                                              'online', 'piutang', 'campuran')),
    catatan           TEXT,
    waktu_bayar       TEXT,
    deleted_at        TEXT,
    sync_status       INTEGER NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2)),
    created_at        TEXT NOT NULL,
    updated_at        TEXT NOT NULL
);

CREATE TABLE transaction_items (
    id                     TEXT PRIMARY KEY,
    transaction_id         TEXT NOT NULL REFERENCES transactions (id) ON DELETE RESTRICT,
    product_id             TEXT NOT NULL REFERENCES products (id),
    variant_id             TEXT REFERENCES product_variants (id),
    variant_nama_snapshot  TEXT,
    nama_snapshot          TEXT NOT NULL,
    sku_snapshot           TEXT,
    qty                    INTEGER NOT NULL DEFAULT 1 CHECK (qty > 0),
    harga_jual             INTEGER NOT NULL CHECK (harga_jual >= 0),
    harga_modal            INTEGER NOT NULL CHECK (harga_modal >= 0),
    diskon_item            INTEGER NOT NULL DEFAULT 0 CHECK (diskon_item >= 0),
    subtotal               INTEGER NOT NULL CHECK (subtotal >= 0),
    qty_refund             INTEGER NOT NULL DEFAULT 0 CHECK (qty_refund >= 0 AND qty_refund <= qty),
    catatan                TEXT
);

CREATE TABLE transaction_item_modifiers (
    id                  TEXT PRIMARY KEY,
    transaction_item_id TEXT NOT NULL REFERENCES transaction_items (id) ON DELETE CASCADE,
    modifier_id         TEXT REFERENCES modifiers (id),
    nama_snapshot       TEXT NOT NULL,
    harga_snapshot      INTEGER NOT NULL DEFAULT 0 CHECK (harga_snapshot >= 0)
);

CREATE TABLE payments (
    id             TEXT PRIMARY KEY,
    transaction_id TEXT NOT NULL REFERENCES transactions (id) ON DELETE RESTRICT,
    metode         TEXT NOT NULL
                   CHECK (metode IN ('tunai', 'qris', 'transfer', 'kartu', 'online', 'piutang')),
    jumlah         INTEGER NOT NULL CHECK (jumlah > 0),
    referensi      TEXT,
    status         TEXT NOT NULL DEFAULT 'sukses'
                   CHECK (status IN ('pending', 'sukses', 'gagal', 'refund')),
    waktu          TEXT,
    created_at     TEXT NOT NULL
);

CREATE TABLE refunds (
    id             TEXT PRIMARY KEY,
    transaction_id TEXT NOT NULL REFERENCES transactions (id) ON DELETE RESTRICT,
    nomor          TEXT NOT NULL UNIQUE,
    total_refund   INTEGER NOT NULL CHECK (total_refund > 0),
    metode         TEXT NOT NULL CHECK (metode IN ('tunai', 'qris', 'transfer')),
    terima_barang  INTEGER NOT NULL DEFAULT 1 CHECK (terima_barang IN (0, 1)),
    detail         TEXT NOT NULL, -- JSON [{transaction_item_id, qty, harga_modal}]
    alasan         TEXT NOT NULL,
    user_id        TEXT NOT NULL REFERENCES users (id),
    created_at     TEXT NOT NULL
);

CREATE TABLE discounts (
    id                TEXT PRIMARY KEY,
    nama              TEXT NOT NULL,
    tipe              TEXT NOT NULL CHECK (tipe IN ('persen', 'nominal')),
    nilai             INTEGER NOT NULL CHECK (nilai >= 0),
    max_diskon        INTEGER CHECK (max_diskon IS NULL OR max_diskon >= 0),
    min_belanja       INTEGER NOT NULL DEFAULT 0 CHECK (min_belanja >= 0),
    butuh_pin_di_atas INTEGER NOT NULL DEFAULT 0 CHECK (butuh_pin_di_atas IN (0, 1)),
    is_active         INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    mulai_at          TEXT,
    selesai_at        TEXT,
    created_at        TEXT NOT NULL,
    updated_at        TEXT NOT NULL
);

CREATE TABLE vouchers (
    id                TEXT PRIMARY KEY,
    kode              TEXT NOT NULL UNIQUE,
    discount_id       TEXT NOT NULL REFERENCES discounts (id),
    kuota             INTEGER CHECK (kuota IS NULL OR kuota >= 1),
    terpakai          INTEGER NOT NULL DEFAULT 0 CHECK (terpakai >= 0),
    maks_per_pelanggan INTEGER NOT NULL DEFAULT 1 CHECK (maks_per_pelanggan >= 1),
    mulai_at          TEXT,
    selesai_at        TEXT,
    is_active         INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    created_at        TEXT NOT NULL,
    updated_at        TEXT NOT NULL
);

CREATE TABLE taxes (
    id         TEXT PRIMARY KEY,
    nama       TEXT NOT NULL,
    persen     INTEGER NOT NULL DEFAULT 0 CHECK (persen BETWEEN 0 AND 10000),
    tipe       TEXT NOT NULL DEFAULT 'exclusive' CHECK (tipe IN ('inclusive', 'exclusive')),
    is_default INTEGER NOT NULL DEFAULT 0 CHECK (is_default IN (0, 1)),
    is_active  INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    urutan     INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE stock_movements (
    id             TEXT PRIMARY KEY,
    product_id     TEXT NOT NULL REFERENCES products (id),
    variant_id     TEXT REFERENCES product_variants (id),
    tipe           TEXT NOT NULL
                   CHECK (tipe IN ('penjualan', 'pembelian', 'opname', 'penyesuaian',
                                   'retur_pelanggan', 'retur_supplier', 'void',
                                   'bahan_baku_terpakai')),
    qty            INTEGER NOT NULL,
    qty_sebelum    INTEGER NOT NULL,
    qty_sesudah    INTEGER NOT NULL,
    referensi_tipe TEXT,
    referensi_id   TEXT,
    user_id        TEXT REFERENCES users (id),
    catatan        TEXT,
    created_at     TEXT NOT NULL,
    CHECK (qty_sesudah = qty_sebelum + qty)
);

CREATE TABLE purchase_orders (
    id          TEXT PRIMARY KEY,
    nomor       TEXT NOT NULL UNIQUE,
    supplier_id TEXT NOT NULL REFERENCES suppliers (id),
    status      TEXT NOT NULL DEFAULT 'draft'
                CHECK (status IN ('draft', 'dikirim', 'sebagian', 'selesai', 'batal')),
    total       INTEGER NOT NULL DEFAULT 0 CHECK (total >= 0),
    tanggal     TEXT NOT NULL,
    catatan     TEXT,
    user_id     TEXT NOT NULL REFERENCES users (id),
    deleted_at  TEXT,
    created_at  TEXT NOT NULL,
    updated_at  TEXT NOT NULL
);

CREATE TABLE purchase_order_items (
    id                TEXT PRIMARY KEY,
    purchase_order_id TEXT NOT NULL REFERENCES purchase_orders (id) ON DELETE CASCADE,
    product_id        TEXT NOT NULL REFERENCES products (id),
    qty_dipesan       INTEGER NOT NULL CHECK (qty_dipesan > 0),
    qty_diterima      INTEGER NOT NULL DEFAULT 0 CHECK (qty_diterima >= 0),
    harga_beli        INTEGER NOT NULL CHECK (harga_beli >= 0),
    subtotal          INTEGER NOT NULL DEFAULT 0 CHECK (subtotal >= 0),
    CHECK (qty_diterima <= qty_dipesan)
);

CREATE TABLE cash_movements (
    id         TEXT PRIMARY KEY,
    shift_id   TEXT NOT NULL REFERENCES shifts (id),
    tipe       TEXT NOT NULL
               CHECK (tipe IN ('masuk', 'keluar', 'penjualan_tunai', 'refund', 'setor')),
    jumlah     INTEGER NOT NULL CHECK (jumlah > 0),
    catatan    TEXT,
    user_id    TEXT NOT NULL REFERENCES users (id),
    created_at TEXT NOT NULL
);

-- ------------------------------------------------------------
-- 4. Sistem
-- ------------------------------------------------------------

CREATE TABLE audit_logs (
    id           TEXT PRIMARY KEY,
    user_id      TEXT REFERENCES users (id),
    aksi         TEXT NOT NULL,
    entitas      TEXT NOT NULL,
    entitas_id   TEXT NOT NULL,
    data_sebelum TEXT,
    data_sesudah TEXT,
    reason       TEXT,
    perangkat    TEXT NOT NULL,
    created_at   TEXT NOT NULL
);

CREATE TABLE settings (
    key        TEXT PRIMARY KEY,
    value      TEXT NOT NULL, -- JSON
    updated_at TEXT NOT NULL
);

CREATE TABLE backups (
    id             TEXT PRIMARY KEY,
    path           TEXT NOT NULL,
    ukuran_bytes   INTEGER NOT NULL CHECK (ukuran_bytes >= 0),
    schema_version INTEGER NOT NULL,
    checksum       TEXT NOT NULL,
    jenis          TEXT NOT NULL CHECK (jenis IN ('lokal', 'drive')),
    status         TEXT NOT NULL CHECK (status IN ('sukses', 'gagal')),
    created_at     TEXT NOT NULL
);

CREATE TABLE sync_queue (
    id              TEXT PRIMARY KEY,
    entitas         TEXT NOT NULL,
    entitas_id      TEXT NOT NULL,
    operasi         TEXT NOT NULL CHECK (operasi IN ('upsert', 'delete')),
    payload         TEXT NOT NULL, -- JSON
    idempotency_key TEXT NOT NULL UNIQUE,
    status          TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'sent', 'acked', 'failed')),
    retry_count     INTEGER NOT NULL DEFAULT 0 CHECK (retry_count >= 0),
    last_error      TEXT,
    created_at      TEXT NOT NULL,
    sent_at         TEXT
);

CREATE TABLE print_jobs (
    id              TEXT PRIMARY KEY,
    tipe            TEXT NOT NULL
                    CHECK (tipe IN ('struk', 'struk_void', 'kitchen', 'rekap_shift', 'test')),
    referensi_id    TEXT,
    printer_tujuan  TEXT CHECK (printer_tujuan IS NULL OR printer_tujuan IN ('pelanggan', 'dapur')),
    payload         TEXT NOT NULL,
    status          TEXT NOT NULL DEFAULT 'pending'
                    CHECK (status IN ('pending', 'printing', 'printed', 'failed', 'skipped')),
    percobaan       INTEGER NOT NULL DEFAULT 0 CHECK (percobaan >= 0 AND percobaan <= 3),
    error_terakhir  TEXT,
    dibuat_at       TEXT NOT NULL,
    selesai_at      TEXT
);

-- ------------------------------------------------------------
-- 5. Index wajib & index FK
-- ------------------------------------------------------------

CREATE UNIQUE INDEX idx_products_barcode ON products (barcode) WHERE barcode IS NOT NULL;
CREATE UNIQUE INDEX idx_variants_barcode ON product_variants (barcode) WHERE barcode IS NOT NULL;
CREATE INDEX idx_products_nama ON products (nama);
CREATE INDEX idx_products_sku ON products (sku);
CREATE INDEX idx_products_kategori ON products (category_id);
CREATE INDEX idx_products_active ON products (is_active, deleted_at);
CREATE INDEX idx_users_deleted ON users (deleted_at);
CREATE INDEX idx_transactions_created_at ON transactions (created_at);
CREATE INDEX idx_transactions_kasir ON transactions (kasir_id);
CREATE INDEX idx_transactions_sumber ON transactions (sumber_order);
CREATE INDEX idx_transactions_metode ON transactions (metode_bayar);
CREATE INDEX idx_transactions_shift ON transactions (shift_id);
CREATE INDEX idx_transactions_status ON transactions (status);
CREATE INDEX idx_items_transaction ON transaction_items (transaction_id);
CREATE INDEX idx_items_product ON transaction_items (product_id);
CREATE INDEX idx_item_modifier ON transaction_item_modifiers (transaction_item_id);
CREATE INDEX idx_payments_transaction ON payments (transaction_id);
CREATE INDEX idx_payments_status ON payments (status);
CREATE INDEX idx_refunds_transaction ON refunds (transaction_id);
CREATE INDEX idx_stock_movements_product ON stock_movements (product_id, created_at);
CREATE INDEX idx_stock_movements_ref ON stock_movements (referensi_tipe, referensi_id);
CREATE INDEX idx_po_supplier ON purchase_orders (supplier_id, status);
CREATE INDEX idx_po_items_po ON purchase_order_items (purchase_order_id);
CREATE INDEX idx_shifts_kasir_status ON shifts (kasir_id, status);
CREATE INDEX idx_cash_movements_shift ON cash_movements (shift_id, created_at);
CREATE INDEX idx_audit_created ON audit_logs (created_at);
CREATE INDEX idx_audit_entity ON audit_logs (entitas, entitas_id);
CREATE INDEX idx_sync_queue_status ON sync_queue (status, created_at);
CREATE INDEX idx_print_jobs_status ON print_jobs (status, dibuat_at);

-- ------------------------------------------------------------
-- 6. Guard integritas: data transaksi/audit tidak boleh dihapus
-- ------------------------------------------------------------

CREATE TRIGGER trg_transactions_no_delete
BEFORE DELETE ON transactions
BEGIN
    SELECT RAISE(ABORT, 'Transaksi tidak boleh dihapus permanen');
END;

CREATE TRIGGER trg_stock_movements_no_update
BEFORE UPDATE ON stock_movements
BEGIN
    SELECT RAISE(ABORT, 'Mutasi stok append-only');
END;

CREATE TRIGGER trg_stock_movements_no_delete
BEFORE DELETE ON stock_movements
BEGIN
    SELECT RAISE(ABORT, 'Mutasi stok append-only');
END;

CREATE TRIGGER trg_audit_logs_no_update
BEFORE UPDATE ON audit_logs
BEGIN
    SELECT RAISE(ABORT, 'Audit log append-only');
END;

CREATE TRIGGER trg_audit_logs_no_delete
BEFORE DELETE ON audit_logs
BEGIN
    SELECT RAISE(ABORT, 'Audit log append-only');
END;

CREATE TRIGGER trg_refunds_no_update
BEFORE UPDATE ON refunds
BEGIN
    SELECT RAISE(ABORT, 'Refund immutable');
END;

CREATE TRIGGER trg_refunds_no_delete
BEFORE DELETE ON refunds
BEGIN
    SELECT RAISE(ABORT, 'Refund immutable');
END;
