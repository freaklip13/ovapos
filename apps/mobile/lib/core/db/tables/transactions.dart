import 'package:drift/drift.dart';

import '_common.dart';
import 'customers.dart';
import 'identity.dart';
import 'master.dart';
import 'shift.dart';

/// A.4 Transaksi, pembayaran, refund, diskon, voucher, dan pajak.
class Transactions extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nomor => text().unique()();
  TextColumn get kasirId => text().references(Users, #id)();
  TextColumn get shiftId => text().nullable().references(Shifts, #id)();
  TextColumn get pelangganId => text().nullable().references(Customers, #id)();
  TextColumn get tipeOrder => text()
      .withDefault(const Constant('retail')).customConstraint("NOT NULL DEFAULT 'retail' NOT NULL DEFAULT 'retail' CHECK (tipe_order IN ('dine_in', 'take_away', 'delivery', 'retail'))")();
  TextColumn get mejaId => text().nullable().references(DiningTables, #id)();
  TextColumn get sumberOrder => text()
      .withDefault(const Constant('pos')).customConstraint("NOT NULL DEFAULT 'pos' NOT NULL DEFAULT 'pos' CHECK (sumber_order IN ('pos', 'online', 'gofood', 'grabfood', 'shopeefood'))")();
  TextColumn get status => text()
      .withDefault(const Constant('draft')).customConstraint("NOT NULL DEFAULT 'draft' NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'hold', 'paid', 'void', 'refund', 'partial_refund'))")();
  IntColumn get subtotal => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (subtotal >= 0)')();
  IntColumn get diskonTransaksi =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (diskon_transaksi >= 0)')();
  /// JSON [{tipe, label, nominal}] rincian komponen diskon untuk struk.
  TextColumn get diskonDetail => text().nullable()();
  IntColumn get pajak => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (pajak >= 0)')();
  IntColumn get service => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (service >= 0)')();
  IntColumn get pembulatan => integer().withDefault(const Constant(0))();
  IntColumn get total => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (total >= 0)')();
  IntColumn get dibayar => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (dibayar >= 0)')();
  IntColumn get kembalian => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (kembalian >= 0)')();
  TextColumn get metodeBayar => text()
      .withDefault(const Constant('tunai')).customConstraint("NOT NULL DEFAULT 'tunai' CHECK (metode_bayar IN ('tunai', 'qris', 'transfer', 'kartu', 'online', 'piutang', 'campuran'))")();
  TextColumn get catatan => text().nullable()();
  TextColumn get waktuBayar => text().nullable()();
  TextColumn get deletedAt => text().nullable()();
  IntColumn get syncStatus =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2))')();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'transactions';
}

class TransactionItems extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get transactionId => text().references(Transactions, #id, onDelete: KeyAction.restrict)();
  TextColumn get productId => text().references(Products, #id)();
  TextColumn get variantId => text().nullable().references(ProductVariants, #id)();
  TextColumn get variantNamaSnapshot => text().nullable()();
  TextColumn get namaSnapshot => text()();
  TextColumn get skuSnapshot => text().nullable()();
  IntColumn get qty => integer().withDefault(const Constant(1)).customConstraint('NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 CHECK (qty > 0)')();
  IntColumn get hargaJual => integer().customConstraint('CHECK (harga_jual >= 0)')();
  IntColumn get hargaModal => integer().customConstraint('CHECK (harga_modal >= 0)')();
  IntColumn get diskonItem => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (diskon_item >= 0)')();
  IntColumn get subtotal => integer().customConstraint('CHECK (subtotal >= 0)')();
  IntColumn get qtyRefund =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (qty_refund >= 0 AND qty_refund <= qty)')();
  TextColumn get catatan => text().nullable()();

  @override
  String get tableName => 'transaction_items';
}

class TransactionItemModifiers extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get transactionItemId =>
      text().references(TransactionItems, #id, onDelete: KeyAction.cascade)();
  TextColumn get modifierId => text().nullable().references(Modifiers, #id)();
  TextColumn get namaSnapshot => text()();
  IntColumn get hargaSnapshot => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (harga_snapshot >= 0)')();

  @override
  String get tableName => 'transaction_item_modifiers';
}

class Payments extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get transactionId => text().references(Transactions, #id, onDelete: KeyAction.restrict)();
  TextColumn get metode => text()
      .customConstraint("CHECK (metode IN ('tunai', 'qris', 'transfer', 'kartu', 'online', 'piutang'))")();
  IntColumn get jumlah => integer().customConstraint('CHECK (jumlah > 0)')();
  TextColumn get referensi => text().nullable()();
  TextColumn get status => text()
      .withDefault(const Constant('sukses')).customConstraint("NOT NULL DEFAULT 'sukses' NOT NULL DEFAULT 'sukses' CHECK (status IN ('pending', 'sukses', 'gagal', 'refund'))")();
  TextColumn get waktu => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'payments';
}

class Refunds extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get transactionId => text().references(Transactions, #id, onDelete: KeyAction.restrict)();
  TextColumn get nomor => text().unique()();
  IntColumn get totalRefund => integer().customConstraint('CHECK (total_refund > 0)')();
  TextColumn get metode => text().customConstraint("CHECK (metode IN ('tunai', 'qris', 'transfer'))")();
  BoolColumn get terimaBarang => boolean().withDefault(const Constant(true))();
  /// JSON [{transaction_item_id, qty, harga_modal}].
  TextColumn get detail => text()();
  TextColumn get alasan => text()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'refunds';
}

class Discounts extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text()();
  TextColumn get tipe => text().customConstraint("CHECK (tipe IN ('persen', 'nominal'))")();
  IntColumn get nilai => integer().customConstraint('CHECK (nilai >= 0)')();
  IntColumn get maxDiskon => integer().nullable().customConstraint('CHECK (max_diskon IS NULL OR max_diskon >= 0)')();
  IntColumn get minBelanja => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (min_belanja >= 0)')();
  BoolColumn get butuhPinDiAtas => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get mulaiAt => text().nullable()();
  TextColumn get selesaiAt => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'discounts';
}

class Vouchers extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get kode => text().unique()();
  TextColumn get discountId => text().references(Discounts, #id)();
  IntColumn get kuota => integer().nullable().customConstraint('CHECK (kuota IS NULL OR kuota >= 1)')();
  IntColumn get terpakai => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (terpakai >= 0)')();
  IntColumn get maksPerPelanggan =>
      integer().withDefault(const Constant(1)).customConstraint('NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 CHECK (maks_per_pelanggan >= 1)')();
  TextColumn get mulaiAt => text().nullable()();
  TextColumn get selesaiAt => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'vouchers';
}

class Taxes extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text()();
  IntColumn get persen => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (persen BETWEEN 0 AND 10000)')();
  TextColumn get tipe => text()
      .withDefault(const Constant('exclusive')).customConstraint("NOT NULL DEFAULT 'exclusive' NOT NULL DEFAULT 'exclusive' CHECK (tipe IN ('inclusive', 'exclusive'))")();
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get urutan => integer().withDefault(const Constant(0))();

  @override
  String get tableName => 'taxes';
}
