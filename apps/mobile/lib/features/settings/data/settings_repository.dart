import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

/// Akses tabel `settings` (key-value). Value tetap String; parsing JSON
/// dilakukan service layer.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;
  final Map<String, String> _cache = {};

  Future<String?> get(String key) async {
    if (_cache.containsKey(key)) {
      return _cache[key];
    }
    final row = await (_db.select(_db.settings)..where((t) => t.key.equals(key))).getSingleOrNull();
    if (row == null) {
      return null;
    }
    _cache[key] = row.value;
    return row.value;
  }

  Future<void> set(String key, String value) async {
    await _db.into(_db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(
            key: key,
            value: value,
            updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
          ),
        );
    _cache[key] = value;
  }

  Future<Map<String, String>> getAll() async {
    final rows = await _db.select(_db.settings).get();
    return {for (final row in rows) row.key: row.value};
  }

  Future<void> remove(String key) async {
    await (_db.delete(_db.settings)..where((t) => t.key.equals(key))).go();
    _cache.remove(key);
  }
}
