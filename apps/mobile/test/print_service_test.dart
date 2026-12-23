import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/printing/data/escpos_service.dart';
import 'package:ovapos/features/printing/data/print_job_service.dart';
import 'package:ovapos/features/printing/data/print_service.dart';
import 'package:ovapos/features/printing/data/printer_transport.dart';

import 'helpers/db_helper.dart';

class FakeTransport implements PrinterTransport {
  FakeTransport({this.fail = false});

  bool fail;
  int calls = 0;
  List<int>? lastBytes;

  @override
  bool get isConnected => true;

  @override
  Future<void> write(List<int> bytes) async {
    calls++;
    lastBytes = bytes;
    if (fail) {
      throw Exception('printer error');
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late PrintJobService jobs;
  late FakeTransport transport;
  late PrintService service;

  setUp(() {
    db = createInMemoryDb();
    jobs = PrintJobService(db);
    transport = FakeTransport();
    service = PrintService(
      jobs: jobs,
      escpos: const EscPosService(),
      transport: transport,
      db: db,
    );
  });

  tearDown(() => db.close());

  test('processQueue mencetak 1 job dan menandainya printed', () async {
    final id = await jobs.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{"kind":"test"}');

    final result = await service.processQueue();

    expect(result.success, isTrue);
    expect(result.processed, 1);
    expect(transport.calls, 1);
    expect((await jobs.getById(id))?.status, 'printed');
  });

  test('gagal cetak di-retry 3x lalu failed', () async {
    transport.fail = true;
    final id = await jobs.enqueue(tipe: 'test', printerTujuan: 'pelanggan', payload: '{"kind":"test"}');

    final result = await service.processQueue();

    expect(result.failed, 1);
    expect(transport.calls, 3);
    expect((await jobs.getById(id))?.status, 'failed');
  });

  test('antrean kosong menghasilkan no-op sukses', () async {
    final result = await service.processQueue();
    expect(result.success, isTrue);
    expect(result.processed, 0);
    expect(transport.calls, 0);
  });

  test('job struk dirender dari database menjadi bytes', () async {
    await db.into(db.roles).insert(RolesCompanion.insert(nama: 'kasir'));
    final role = await db.select(db.roles).getSingle();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value('u1'),
            nama: 'Budi',
            username: 'budi',
            pinHash: 'hash',
            roleId: role.id,
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p1'), nama: 'Kopi', sku: 'K-1'),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(id: const Value('t1'), nomor: 'TRX-1', kasirId: 'u1'),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            transactionId: 't1',
            productId: 'p1',
            namaSnapshot: 'Kopi',
            hargaJual: 18000,
            hargaModal: 7000,
            subtotal: 18000,
          ),
        );

    await jobs.enqueue(
      tipe: 'struk',
      referensiId: 't1',
      printerTujuan: 'pelanggan',
      payload: jsonEncode({'kind': 'struk', 'transaction_id': 't1'}),
    );

    final result = await service.processQueue();
    expect(result.processed, 1);
    expect(transport.lastBytes, isNotEmpty);
  });
}
