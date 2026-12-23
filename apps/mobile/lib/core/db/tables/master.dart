import 'package:drift/drift.dart';

import '_common.dart';

/// A.2 Master produk, modifier, combo, resep, dan meja.
class Categories extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text().unique()();
  IntColumn get urutan => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (urutan >= 0)')();
  TextColumn get warnaLabel => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get deletedAt => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'categories';
}

class Products extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get nama => text()();
  TextColumn get sku => text().unique()();
  TextColumn get barcode => text().nullable()();
  TextColumn get deskripsi => text().nullable()();
  TextColumn get tipe => text()
      .withDefault(const Constant('retail')).customConstraint("NOT NULL DEFAULT 'retail' NOT NULL DEFAULT 'retail' CHECK (tipe IN ('retail', 'fnb', 'layanan', 'bahan'))")();
  TextColumn get satuan => text().withDefault(const Constant('pcs'))();
  IntColumn get hargaJual => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (harga_jual >= 0)')();
  IntColumn get hargaModal => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (harga_modal >= 0)')();
  BoolColumn get trackStock => boolean().withDefault(const Constant(true))();
  IntColumn get stokMinimum => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (stok_minimum >= 0)')();
  TextColumn get gambarPath => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get isBahanBaku => boolean().withDefault(const Constant(false))();
  TextColumn get deletedAt => text().nullable()();
  IntColumn get syncStatus =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2))')();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'products';
}

class ProductVariants extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get productId => text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get nama => text()();
  TextColumn get sku => text().unique()();
  TextColumn get barcode => text().nullable()();
  IntColumn get hargaJual =>
      integer().nullable().customConstraint('CHECK (harga_jual IS NULL OR harga_jual >= 0)')();
  IntColumn get hargaModal =>
      integer().nullable().customConstraint('CHECK (harga_modal IS NULL OR harga_modal >= 0)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get deletedAt => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'product_variants';

  @override
  List<Set<Column>> get uniqueKeys => [
        {productId, nama},
      ];
}

class Modifiers extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text()();
  IntColumn get hargaTambahan =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (harga_tambahan >= 0)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'modifiers';
}

class ModifierGroups extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text()();
  BoolColumn get isRequired => boolean().withDefault(const Constant(false))();
  IntColumn get minPilih => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (min_pilih >= 0)')();
  IntColumn get maxPilih => integer().withDefault(const Constant(1)).customConstraint('NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 CHECK (max_pilih >= 1)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'modifier_groups';

  @override
  List<String> get customConstraints => ['CHECK (min_pilih <= max_pilih)'];
}

class ProductModifiers extends Table {
  TextColumn get productId => text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get modifierGroupId =>
      text().references(ModifierGroups, #id, onDelete: KeyAction.cascade)();

  @override
  String get tableName => 'product_modifiers';

  @override
  Set<Column> get primaryKey => {productId, modifierGroupId};
}

class ProductCombos extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get productId => text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get nama => text()();
  IntColumn get harga => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (harga >= 0)')();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'product_combos';
}

class ComboItems extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get comboId => text().references(ProductCombos, #id, onDelete: KeyAction.cascade)();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get variantId => text().nullable().references(ProductVariants, #id)();
  IntColumn get qty => integer().withDefault(const Constant(1)).customConstraint('NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 CHECK (qty > 0)')();

  @override
  String get tableName => 'combo_items';
}

class ProductRecipes extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get productId => text().references(Products, #id, onDelete: KeyAction.cascade)();
  TextColumn get variantId => text().nullable().references(ProductVariants, #id)();
  TextColumn get bahanId => text().references(Products, #id)();
  IntColumn get qty => integer().customConstraint('CHECK (qty > 0)')();
  TextColumn get satuan => text()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'product_recipes';

  @override
  List<Set<Column>> get uniqueKeys => [
        {productId, variantId, bahanId},
      ];
}

class DiningTables extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text().unique()();
  TextColumn get area => text().nullable()();
  IntColumn get kapasitas => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (kapasitas >= 0)')();
  TextColumn get status => text()
      .withDefault(const Constant('kosong')).customConstraint("NOT NULL DEFAULT 'kosong' NOT NULL DEFAULT 'kosong' CHECK (status IN ('kosong', 'terisi', 'reserved'))")();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'tables';
}
