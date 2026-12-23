import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';

void main() {
  test('baris settings dapat disimpan dan dibaca kembali', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.settings).insert(
          SettingsCompanion.insert(
            key: 'store.nama',
            value: '"OvaPOS"',
            updatedAt: DateTime.utc(2026, 12, 23).toIso8601String(),
          ),
        );

    final row = await (db.select(db.settings)
          ..where((t) => t.key.equals('store.nama')))
        .getSingle();

    expect(row.value, '"OvaPOS"');
  });
}
