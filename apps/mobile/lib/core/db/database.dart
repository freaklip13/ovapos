import 'package:drift/drift.dart';

import 'tables/_common.dart';
import 'tables/customers.dart';
import 'tables/identity.dart';
import 'tables/inventory.dart';
import 'tables/master.dart';
import 'tables/shift.dart';
import 'tables/suppliers.dart';
import 'tables/system.dart';
import 'tables/transactions.dart';

part 'database.g.dart';

/// Database lokal OvaPOS v1 (34 tabel, docs/02-database.md).
@DriftDatabase(
  tables: [
    // Identitas & akses
    Users, Roles, Permissions,
    // Master
    Categories, Products, ProductVariants, Modifiers, ModifierGroups,
    ProductModifiers, ProductCombos, ComboItems, ProductRecipes, DiningTables,
    // Pelanggan & supplier
    CustomerTiers, Customers, Suppliers,
    // Transaksi
    Transactions, TransactionItems, TransactionItemModifiers, Payments,
    Refunds, Discounts, Vouchers, Taxes,
    // Stok & pembelian
    StockMovements, PurchaseOrders, PurchaseOrderItems,
    // Shift & kas
    Shifts, CashMovements,
    // Sistem
    AuditLogs, Settings, Backups, SyncQueue, PrintJobs,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          for (final statement in _indexStatements) {
            await customStatement(statement);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

/// Index wajib (02a-drift-schema-v1.sql). Partial unique index untuk barcode
/// tidak dapat dideklarasikan lewat Drift, jadi dibuat di `onCreate`.
const List<String> _indexStatements = [
  'CREATE UNIQUE INDEX idx_products_barcode ON products (barcode) WHERE barcode IS NOT NULL',
  'CREATE UNIQUE INDEX idx_variants_barcode ON product_variants (barcode) WHERE barcode IS NOT NULL',
  'CREATE INDEX idx_products_nama ON products (nama)',
  'CREATE INDEX idx_products_sku ON products (sku)',
  'CREATE INDEX idx_products_kategori ON products (category_id)',
  'CREATE INDEX idx_products_active ON products (is_active, deleted_at)',
  'CREATE INDEX idx_users_deleted ON users (deleted_at)',
  'CREATE INDEX idx_transactions_created_at ON transactions (created_at)',
  'CREATE INDEX idx_transactions_kasir ON transactions (kasir_id)',
  'CREATE INDEX idx_transactions_sumber ON transactions (sumber_order)',
  'CREATE INDEX idx_transactions_metode ON transactions (metode_bayar)',
  'CREATE INDEX idx_transactions_shift ON transactions (shift_id)',
  'CREATE INDEX idx_transactions_status ON transactions (status)',
  'CREATE INDEX idx_items_transaction ON transaction_items (transaction_id)',
  'CREATE INDEX idx_items_product ON transaction_items (product_id)',
  'CREATE INDEX idx_item_modifier ON transaction_item_modifiers (transaction_item_id)',
  'CREATE INDEX idx_payments_transaction ON payments (transaction_id)',
  'CREATE INDEX idx_payments_status ON payments (status)',
  'CREATE INDEX idx_refunds_transaction ON refunds (transaction_id)',
  'CREATE INDEX idx_stock_movements_product ON stock_movements (product_id, created_at)',
  'CREATE INDEX idx_stock_movements_ref ON stock_movements (referensi_tipe, referensi_id)',
  'CREATE INDEX idx_po_supplier ON purchase_orders (supplier_id, status)',
  'CREATE INDEX idx_po_items_po ON purchase_order_items (purchase_order_id)',
  'CREATE INDEX idx_shifts_kasir_status ON shifts (kasir_id, status)',
  'CREATE INDEX idx_cash_movements_shift ON cash_movements (shift_id, created_at)',
  'CREATE INDEX idx_audit_created ON audit_logs (created_at)',
  'CREATE INDEX idx_audit_entity ON audit_logs (entitas, entitas_id)',
  'CREATE INDEX idx_sync_queue_status ON sync_queue (status, created_at)',
  'CREATE INDEX idx_print_jobs_status ON print_jobs (status, dibuat_at)',
];
