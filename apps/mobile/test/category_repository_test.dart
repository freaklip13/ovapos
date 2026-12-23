import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/categories/data/category_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late CategoryRepository repo;

  setUp(() {
    db = createInMemoryDb();
    repo = CategoryRepository(db);
  });

  tearDown(() => db.close());

  test('list activeOnly mengecualikan soft-deleted', () async {
    final id = await repo.create(nama: 'Minuman');
    await repo.create(nama: 'Makanan');
    await repo.softDelete(id);

    final rows = await repo.list();
    expect(rows.map((r) => r.nama), ['Makanan']);
    expect((await repo.list(activeOnly: false)).length, 2);
  });

  test('list diurutkan urutan lalu nama', () async {
    await repo.create(nama: 'Zeta', urutan: 2);
    await repo.create(nama: 'Beta', urutan: 1);
    await repo.create(nama: 'Alpha', urutan: 2);

    expect((await repo.list()).map((r) => r.nama).toList(), ['Beta', 'Alpha', 'Zeta']);
  });

  test('save melakukan upsert, bukan duplikasi', () async {
    final id = await repo.create(nama: 'Minuman');
    final row = (await repo.getById(id))!;
    await repo.save(row.copyWith(nama: 'Minuman Segar'));

    final rows = await db.select(db.categories).get();
    expect(rows.length, 1);
    expect(rows.single.nama, 'Minuman Segar');
  });

  test('softDelete lalu restore', () async {
    final id = await repo.create(nama: 'Snack');
    await repo.softDelete(id);
    expect(await repo.getById(id).then((r) => r?.deletedAt), isNotNull);
    await repo.restore(id);
    expect(await repo.getById(id).then((r) => r?.deletedAt), isNull);
  });

  test('isNameTaken case-insensitive', () async {
    await repo.create(nama: 'Kopi');
    expect(await repo.isNameTaken('kopi'), isTrue);
    expect(await repo.isNameTaken('KOPI'), isTrue);
    expect(await repo.isNameTaken('Teh'), isFalse);
  });

  test('isNameTaken mengabaikan excludeId saat edit', () async {
    final id = await repo.create(nama: 'Kopi');
    expect(await repo.isNameTaken('Kopi', excludeId: id), isFalse);
  });
}
