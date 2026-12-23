import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/printing/data/print_job_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late PrintJobService service;

  setUp(() {
    db = createInMemoryDb();
    service = PrintJobService(db);
  });

  tearDown(() => db.close());

  test('enqueue membuat job pending dan nextPending mengambilnya', () async {
    final id = await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');
    final job = await service.nextPending();
    expect(job?.id, id);
    expect(job?.status, 'pending');
  });

  test('FIFO: job pertama diproses lebih dulu', () async {
    final first = await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');
    await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');

    final job = await service.nextPending();
    expect(job?.id, first);
    await service.markPrinted(first);
    expect((await service.nextPending())?.id, isNot(first));
  });

  test('markPrinted mengeluarkan job dari antrean', () async {
    final id = await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');
    await service.markPrinted(id);
    expect(await service.nextPending(), equals(null));
  });

  test('incrementAttempt maksimal 3 percobaan', () async {
    final id = await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');
    expect(await service.incrementAttempt(id, 'e1'), isTrue);
    expect(await service.incrementAttempt(id, 'e2'), isTrue);
    expect(await service.incrementAttempt(id, 'e3'), isFalse);

    final job = await service.getById(id);
    expect(job?.percobaan, 3);
    expect(job?.status, 'failed');
  });

  test('cleanupOld menghapus job printed lebih dari 7 hari', () async {
    final id = await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');
    await service.markPrinted(id);
    final old = DateTime.now().toUtc().subtract(const Duration(days: 8)).toIso8601String();
    await (db.update(db.printJobs)..where((t) => t.id.equals(id))).write(
      PrintJobsCompanion(selesaiAt: Value(old)),
    );

    expect(await service.cleanupOld(), 1);
    expect(await db.select(db.printJobs).get(), isEmpty);
  });

  test('listPending memuat pending dan failed', () async {
    final a = await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');
    final b = await service.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{}');
    await service.markFailed(b, 'gagal');

    final rows = await service.listPending();
    expect(rows.map((r) => r.id).toSet(), {a, b});
  });
}
