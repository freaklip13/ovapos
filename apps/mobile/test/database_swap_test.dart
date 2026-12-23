import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/di/providers.dart';

import 'helpers/db_helper.dart';
import 'helpers/test_database_notifier.dart';

void main() {
  test('DatabaseNotifier.replace mengganti instance DB', () {
    final db1 = createInMemoryDb();
    final db2 = createInMemoryDb();
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWith(() => TestDatabaseNotifier(db1))],
    );
    addTearDown(() async {
      container.dispose();
      await db1.close();
      await db2.close();
    });

    expect(container.read(databaseProvider), same(db1));
    container.read(databaseProvider.notifier).replace(db2);
    expect(container.read(databaseProvider), same(db2));
  });

  test('repository downstream menulis ke DB baru setelah replace', () async {
    final db1 = createInMemoryDb();
    final db2 = createInMemoryDb();
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWith(() => TestDatabaseNotifier(db1))],
    );
    addTearDown(() async {
      container.dispose();
      await db1.close();
      await db2.close();
    });

    await container.read(settingsRepositoryProvider).set('k', 'v1');
    container.read(databaseProvider.notifier).replace(db2);
    await container.read(settingsRepositoryProvider).set('k', 'v2');

    final row1 = await (db1.select(db1.settings)..where((t) => t.key.equals('k'))).getSingle();
    final row2 = await (db2.select(db2.settings)..where((t) => t.key.equals('k'))).getSingle();
    expect(row1.value, 'v1');
    expect(row2.value, 'v2');
  });
}
