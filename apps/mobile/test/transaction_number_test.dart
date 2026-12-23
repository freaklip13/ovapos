import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/transactions/data/transaction_number.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  const service = TransactionNumberService();

  setUp(() => db = createInMemoryDb());
  tearDown(() => db.close());

  String today() {
    final now = DateTime.now();
    return '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
  }

  test('nomor pertama hari ini adalah 0001', () async {
    expect(await service.nextNumber(db), 'TRX-${today()}-0001');
  });

  test('nomor kedua hari yang sama adalah 0002', () async {
    await service.nextNumber(db);
    expect(await service.nextNumber(db), 'TRX-${today()}-0002');
  });

  test('tanggal berbeda mereset sequence ke 0001', () async {
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: 'transaction.counter_date', value: '20000101'),
        );
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: 'transaction.counter_seq', value: '9'),
        );

    expect(await service.nextNumber(db), 'TRX-${today()}-0001');
  });
}
