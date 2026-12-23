import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/transactions/data/transaction_repository.dart';

import 'helpers/db_helper.dart';

String iso(DateTime dt) => dt.toUtc().toIso8601String();

void main() {
  late AppDatabase db;
  late TransactionRepository repo;

  setUp(() async {
    db = createInMemoryDb();
    repo = TransactionRepository(db);

    await db.into(db.roles).insert(RolesCompanion.insert(id: const Value('r1'), nama: 'kasir'));
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value('u1'),
            nama: 'Budi',
            username: 'budi',
            pinHash: 'hash',
            roleId: 'r1',
          ),
        );
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value('u2'),
            nama: 'Siti',
            username: 'siti',
            pinHash: 'hash',
            roleId: 'r1',
          ),
        );

    Future<void> tx(String id, String kasir, String status, DateTime at, {String? deleted}) {
      return repo.saveHeader(TransactionsCompanion.insert(
        id: Value(id),
        nomor: 'TRX-$id',
        kasirId: kasir,
        status: Value(status),
        createdAt: Value(iso(at)),
        deletedAt: Value(deleted),
      ));
    }

    await tx('t1', 'u1', 'paid', DateTime.utc(2026, 12, 20, 10));
    await tx('t2', 'u1', 'void', DateTime.utc(2026, 12, 22, 10));
    await tx('t3', 'u2', 'paid', DateTime.utc(2026, 12, 23, 10), deleted: iso(DateTime.utc(2026, 12, 23, 11)));
    await tx('t4', 'u2', 'paid', DateTime.utc(2026, 12, 23, 12));
  });

  tearDown(() => db.close());

  test('listByDateRange mengembalikan transaksi dalam rentang, tanpa yang terhapus', () async {
    final rows = await repo.listByDateRange(
      DateTime.utc(2026, 12, 16),
      DateTime.utc(2026, 12, 24),
    );
    expect(rows.map((r) => r.id).toSet(), {'t1', 't2', 't4'});
  });

  test('filter status', () async {
    final rows = await repo.listByDateRange(
      DateTime.utc(2026, 12, 16),
      DateTime.utc(2026, 12, 24),
      status: 'paid',
    );
    expect(rows.map((r) => r.id).toSet(), {'t1', 't4'});
  });

  test('filter kasir', () async {
    final rows = await repo.listByDateRange(
      DateTime.utc(2026, 12, 16),
      DateTime.utc(2026, 12, 24),
      kasirId: 'u2',
    );
    expect(rows.map((r) => r.id).toSet(), {'t4'});
  });

  test('getById mengembalikan header', () async {
    final row = await repo.getById('t1');
    expect(row?.nomor, 'TRX-t1');
  });
}
