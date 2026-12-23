import 'package:drift/drift.dart';

import '_common.dart';
import 'identity.dart';
import 'master.dart';
import 'suppliers.dart';

/// A.5 Mutasi stok dan pembelian.
class StockMovements extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get variantId => text().nullable().references(ProductVariants, #id)();
  TextColumn get tipe => text().customConstraint(
      "CHECK (tipe IN ('penjualan', 'pembelian', 'opname', 'penyesuaian', 'retur_pelanggan', 'retur_supplier', 'void', 'bahan_baku_terpakai'))")();
  IntColumn get qty => integer()();
  IntColumn get qtySebelum => integer()();
  IntColumn get qtySesudah => integer()();
  TextColumn get referensiTipe => text().nullable()();
  TextColumn get referensiId => text().nullable()();
  TextColumn get userId => text().nullable().references(Users, #id)();
  TextColumn get catatan => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'stock_movements';

  @override
  List<String> get customConstraints => ['CHECK (qty_sesudah = qty_sebelum + qty)'];
}

class PurchaseOrders extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nomor => text().unique()();
  TextColumn get supplierId => text().references(Suppliers, #id)();
  TextColumn get status => text()
      .withDefault(const Constant('draft')).customConstraint("NOT NULL DEFAULT 'draft' NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'dikirim', 'sebagian', 'selesai', 'batal'))")();
  IntColumn get total => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (total >= 0)')();
  TextColumn get tanggal => text().clientDefault(nowUtcIso)();
  TextColumn get catatan => text().nullable()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get deletedAt => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'purchase_orders';
}

class PurchaseOrderItems extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get purchaseOrderId =>
      text().references(PurchaseOrders, #id, onDelete: KeyAction.cascade)();
  TextColumn get productId => text().references(Products, #id)();
  IntColumn get qtyDipesan => integer().customConstraint('CHECK (qty_dipesan > 0)')();
  IntColumn get qtyDiterima => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (qty_diterima >= 0)')();
  IntColumn get hargaBeli => integer().customConstraint('CHECK (harga_beli >= 0)')();
  IntColumn get subtotal => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (subtotal >= 0)')();

  @override
  String get tableName => 'purchase_order_items';

  @override
  List<String> get customConstraints => ['CHECK (qty_diterima <= qty_dipesan)'];
}
