import 'package:drift/drift.dart';

/// Tabel key-value pengaturan (docs/02-database.md, A.7).
class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  TextColumn get updatedAt => text()();

  @override
  Set<Column> get primaryKey => {key};
}
