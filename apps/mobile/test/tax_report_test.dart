import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/reports/data/report_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late ReportService service;

  setUp(() async {
    db = createInMemoryDb();
    service = ReportService(db);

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
  });

  tearDown(() => db.close());

  Future<void> setSetting(String key, String value) {
    return db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: key, value: value),
        );
  }

  Future<void> addTx(
    String id,
    DateTime at, {
    String status = 'paid',
    int subtotal = 0,
    int diskon = 0,
    int pajak = 0,
    String? deletedAt,
  }) {
    return db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: Value(id),
            nomor: 'TRX-$id',
            kasirId: 'u1',
            status: Value(status),
            subtotal: Value(subtotal),
            diskonTransaksi: Value(diskon),
            pajak: Value(pajak),
            total: Value(subtotal - diskon + pajak),
            dibayar: Value(subtotal - diskon + pajak),
            deletedAt: Value(deletedAt),
            createdAt: Value(at.toIso8601String()),
          ),
        );
  }

  test('DPP exclusive = subtotal − diskon_transaksi', () async {
    await setSetting('taxes.tipe', 'exclusive');
    await addTx(
      't1',
      DateTime.utc(2026, 12, 23, 3),
      subtotal: 100000,
      diskon: 10000,
      pajak: 9900,
    );

    final report = await service.taxReport(
      from: DateTime(2026, 12, 23),
      to: DateTime(2026, 12, 23),
    );
    expect(report.dppTotal, 90000);
    expect(report.pajakTotal, 9900);
    expect(report.transaksiCount, 1);
    expect(report.rows.single.dpp, 90000);
    expect(report.rows.single.pajak, 9900);
  });

  test('DPP inclusive = (subtotal − diskon_transaksi) − pajak', () async {
    await setSetting('taxes.tipe', 'inclusive');
    await addTx(
      't1',
      DateTime.utc(2026, 12, 23, 3),
      subtotal: 121000,
      diskon: 10000,
      pajak: 11000,
    );

    final report = await service.taxReport(
      from: DateTime(2026, 12, 23),
      to: DateTime(2026, 12, 23),
    );
    expect(report.dppTotal, 100000);
    expect(report.pajakTotal, 11000);
    expect(report.effectiveRate, closeTo(11.0, 0.0001));
  });

  test('void dan arsip dikecualikan dari perhitungan pajak', () async {
    await setSetting('taxes.tipe', 'exclusive');
    await addTx(
      'paid',
      DateTime.utc(2026, 12, 23, 3),
      subtotal: 50000,
      pajak: 5500,
    );
    await addTx(
      'void',
      DateTime.utc(2026, 12, 23, 4),
      status: 'void',
      subtotal: 100000,
      pajak: 11000,
    );
    await addTx(
      'arsip',
      DateTime.utc(2026, 12, 23, 5),
      subtotal: 80000,
      pajak: 8800,
      deletedAt: '2026-12-23T06:00:00.000Z',
    );

    final report = await service.taxReport(
      from: DateTime(2026, 12, 23),
      to: DateTime(2026, 12, 23),
    );
    expect(report.transaksiCount, 1);
    expect(report.dppTotal, 50000);
    expect(report.pajakTotal, 5500);
  });

  test('batas hari mengikuti timezone toko', () async {
    await setSetting('store.timezone', 'Asia/Jayapura'); // UTC+9
    await setSetting('taxes.tipe', 'exclusive');

    // 22/12 23:30 WIT
    await addTx('malam', DateTime.utc(2026, 12, 22, 14, 30), subtotal: 10000, pajak: 1100);
    // 23/12 00:30 WIT
    await addTx('pagi', DateTime.utc(2026, 12, 22, 15, 30), subtotal: 20000, pajak: 2200);

    final report = await service.taxReport(
      from: DateTime(2026, 12, 22),
      to: DateTime(2026, 12, 22),
    );
    expect(report.transaksiCount, 1);
    expect(report.dppTotal, 10000);
    expect(report.pajakTotal, 1100);
    expect(report.rows.single.periode, DateTime(2026, 12, 22));
  });

  test('effective rate = pajakTotal / dppTotal × 100', () async {
    await setSetting('taxes.tipe', 'exclusive');
    await addTx('t1', DateTime.utc(2026, 12, 23, 2), subtotal: 100000, pajak: 11000);
    await addTx('t2', DateTime.utc(2026, 12, 23, 3), subtotal: 50000, pajak: 5500);

    final report = await service.taxReport(
      from: DateTime(2026, 12, 23),
      to: DateTime(2026, 12, 23),
    );
    expect(report.dppTotal, 150000);
    expect(report.pajakTotal, 16500);
    expect(report.effectiveRate, closeTo(11.0, 0.0001));
  });
}
