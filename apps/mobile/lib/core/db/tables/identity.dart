import 'package:drift/drift.dart';

import '_common.dart';

/// A.1 Identitas & akses (docs/02-database.md).
class Roles extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text().unique()();
  TextColumn get deskripsi => text().nullable()();
  BoolColumn get isSystem => boolean().withDefault(const Constant(false))();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'roles';
}

class Users extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get nama => text()();
  TextColumn get username => text().unique()();
  TextColumn get pinHash => text()();
  TextColumn get roleId => text().references(Roles, #id)();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get lastLoginAt => text().nullable()();
  TextColumn get deletedAt => text().nullable()();
  IntColumn get syncStatus =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (sync_status IN (0, 1, 2))')();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'users';
}

class Permissions extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get roleId => text().references(Roles, #id, onDelete: KeyAction.cascade)();
  TextColumn get code => text()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'permissions';

  @override
  List<Set<Column>> get uniqueKeys => [
        {roleId, code},
      ];
}
