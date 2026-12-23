import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/features/settings/data/settings_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  final db = createInMemoryDb();
  final repo = SettingsRepository(db);

  tearDownAll(db.close);

  test('set lalu get mengembalikan nilai', () async {
    await repo.set('k', 'v');
    expect(await repo.get('k'), 'v');
  });

  test('set kedua menimpa nilai (upsert)', () async {
    await repo.set('k', 'v2');
    expect(await repo.get('k'), 'v2');
  });

  test('get key tidak ada mengembalikan null', () async {
    expect(await repo.get('tidak-ada'), isNull);
  });

  test('getAll mengembalikan semua key', () async {
    await repo.set('a', '1');
    await repo.set('b', '2');
    final all = await repo.getAll();
    expect(all, containsPair('a', '1'));
    expect(all, containsPair('b', '2'));
    expect(all['k'], 'v2');
  });

  test('remove menghapus key dari DB dan cache', () async {
    await repo.set('hapus', 'x');
    await repo.remove('hapus');
    expect(await repo.get('hapus'), isNull);
    expect((await repo.getAll()).containsKey('hapus'), isFalse);
  });
}
