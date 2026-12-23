import 'dart:io';

import 'package:drift/drift.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/backup/data/export_data_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late Directory dir;
  late ExportDataService service;

  setUp(() async {
    db = createInMemoryDb();
    dir = await Directory.systemTemp.createTemp('ovapos_export_data_');
    service = ExportDataService(db, outputDirectory: () async => dir);

    await db.into(db.settings).insert(
          SettingsCompanion.insert(key: 'store.nama', value: 'Toko Ova'),
        );
    await db.into(db.roles).insert(RolesCompanion.insert(nama: 'owner'));
    final role = await db.select(db.roles).getSingle();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value('u1'),
            nama: 'Owner',
            username: 'owner',
            pinHash: 'rahasia-hash',
            roleId: role.id,
          ),
        );
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p1'), nama: 'Kopi', sku: 'K-1'),
        );
    await db.into(db.customers).insert(
          CustomersCompanion.insert(id: const Value('c1'), nama: 'Siti'),
        );
    await db.into(db.shifts).insert(
          ShiftsCompanion.insert(id: const Value('s1'), kasirId: 'u1'),
        );
    for (final entry in {
      't1': DateTime.utc(2026, 12, 20, 3),
      't2': DateTime.utc(2026, 12, 23, 3),
    }.entries) {
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: Value(entry.key),
              nomor: 'TRX-${entry.key}',
              kasirId: 'u1',
              shiftId: const Value('s1'),
              status: const Value('paid'),
              subtotal: const Value(10000),
              total: const Value(10000),
              createdAt: Value(entry.value.toIso8601String()),
            ),
          );
      await db.into(db.transactionItems).insert(
            TransactionItemsCompanion.insert(
              transactionId: entry.key,
              productId: 'p1',
              namaSnapshot: 'Kopi',
              hargaJual: 10000,
              hargaModal: 4000,
              subtotal: 10000,
            ),
          );
      await db.into(db.payments).insert(
            PaymentsCompanion.insert(transactionId: entry.key, metode: 'tunai', jumlah: 10000),
          );
      await db.into(db.stockMovements).insert(
            StockMovementsCompanion.insert(
              productId: 'p1',
              tipe: 'penjualan',
              qty: -1,
              qtySebelum: 10,
              qtySesudah: 9,
            ),
          );
    }
  });

  tearDown(() async {
    await db.close();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  test('exportAllData menghasilkan XLSX valid dengan 10 sheet', () async {
    final file = await service.exportAllData();
    final bytes = await file.readAsBytes();

    expect(file.path, contains('ovapos-data-export-'));
    expect(bytes.sublist(0, 4), [0x50, 0x4B, 0x03, 0x04]);

    final excel = Excel.decodeBytes(bytes);
    expect(
      excel.tables.keys,
      containsAll([
        'products', 'transactions', 'transaction_items', 'payments', 'refunds',
        'customers', 'staff', 'stock_movements', 'shifts', 'cash_movements',
      ]),
    );
  });

  test('sheet staff tidak memuat pin_hash', () async {
    final file = await service.exportAllData();
    final excel = Excel.decodeBytes(await file.readAsBytes());
    final staff = excel.tables['staff']!;
    final text = staff.rows
        .expand((row) => row)
        .whereType<Data>()
        .map((cell) => cell.value.toString())
        .join(' ');

    expect(text, isNot(contains('pin_hash')));
    expect(text, isNot(contains('rahasia-hash')));
  });

  test('filter periode membatasi sheet transactions', () async {
    final file = await service.exportAllData(
      from: DateTime(2026, 12, 23),
      to: DateTime(2026, 12, 23),
    );
    final excel = Excel.decodeBytes(await file.readAsBytes());
    final sheet = excel.tables['transactions']!;

    // 4 baris konteks + 1 header + 1 data
    expect(sheet.rows.length, 6);
  });
}
