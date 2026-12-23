import 'package:drift/drift.dart';

import '_common.dart';
import 'identity.dart';

/// A.6 Shift dan pergerakan kas.
class Shifts extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get kasirId => text().references(Users, #id)();
  TextColumn get dibukaAt => text().clientDefault(nowUtcIso)();
  TextColumn get ditutupAt => text().nullable()();
  IntColumn get kasAwal => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (kas_awal >= 0)')();
  IntColumn get totalPenjualanTunai => integer().withDefault(const Constant(0))();
  IntColumn get kasSistem => integer().nullable()();
  IntColumn get kasAkhir => integer().nullable()();
  IntColumn get selisih => integer().nullable()();
  TextColumn get status => text()
      .withDefault(const Constant('open')).customConstraint("NOT NULL DEFAULT 'open' NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'closed'))")();
  TextColumn get catatan => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'shifts';
}

class CashMovements extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get shiftId => text().references(Shifts, #id)();
  TextColumn get tipe => text()
      .customConstraint("CHECK (tipe IN ('masuk', 'keluar', 'penjualan_tunai', 'refund', 'setor'))")();
  IntColumn get jumlah => integer().customConstraint('CHECK (jumlah > 0)')();
  TextColumn get catatan => text().nullable()();
  TextColumn get userId => text().references(Users, #id)();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'cash_movements';
}
