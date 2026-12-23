import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

class TableRepository {
  TableRepository(this._db);

  final AppDatabase _db;

  Future<List<DiningTable>> available() {
    return (_db.select(_db.diningTables)
          ..where((t) => t.isActive.equals(true) & t.status.equals('kosong')))
        .get();
  }
}
