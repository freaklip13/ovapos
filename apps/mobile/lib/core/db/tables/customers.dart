import 'package:drift/drift.dart';

import '_common.dart';

/// A.3 Pelanggan dan tier loyalitas.
class CustomerTiers extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text().unique()();
  IntColumn get minTotalBelanja =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (min_total_belanja >= 0)')();
  IntColumn get diskonPersen =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (diskon_persen BETWEEN 0 AND 10000)')();
  IntColumn get poinMultiplier =>
      integer().withDefault(const Constant(1)).customConstraint('NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 NOT NULL DEFAULT 1 CHECK (poin_multiplier >= 1)')();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'customer_tiers';
}

class Customers extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text()();
  TextColumn get telepon => text().nullable().unique()();
  TextColumn get email => text().nullable()();
  TextColumn get tierId => text().nullable().references(CustomerTiers, #id)();
  IntColumn get poin => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (poin >= 0)')();
  IntColumn get totalBelanja =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (total_belanja >= 0)')();
  IntColumn get piutang => integer().withDefault(const Constant(0))();
  TextColumn get catatan => text().nullable()();
  TextColumn get deletedAt => text().nullable()();
  IntColumn get syncStatus =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2))')();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'customers';
}
