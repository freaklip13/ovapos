import 'package:drift/drift.dart';

import '_common.dart';

/// A.3 Supplier.
class Suppliers extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text().unique()();
  TextColumn get telepon => text().nullable()();
  TextColumn get alamat => text().nullable()();
  TextColumn get catatan => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get deletedAt => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'suppliers';
}
