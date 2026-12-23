import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/shift/data/shift_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late ShiftRepository repo;

  setUp(() async {
    db = createInMemoryDb();
    repo = ShiftRepository(db);
    await db.into(db.roles).insert(RolesCompanion.insert(nama: 'owner'));
    final role = await db.select(db.roles).getSingle();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value('u1'),
            nama: 'Owner',
            username: 'owner',
            pinHash: 'hash',
            roleId: role.id,
          ),
        );
  });

  tearDown(() => db.close());

  Future<Shift> open({int kasAwal = 100000}) {
    return repo.openShift(kasirId: 'u1', kasAwal: kasAwal);
  }

  Future<String> addCashSale(String shiftId, int amount) async {
    final txId = 'tx-${DateTime.now().microsecondsSinceEpoch}';
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: Value(txId),
            nomor: 'TRX-$txId',
            kasirId: 'u1',
            shiftId: Value(shiftId),
            status: const Value('paid'),
            total: Value(amount),
            dibayar: Value(amount),
            metodeBayar: const Value('tunai'),
          ),
        );
    await db.into(db.payments).insert(
          PaymentsCompanion.insert(
            transactionId: txId,
            metode: 'tunai',
            jumlah: amount,
            status: const Value('sukses'),
          ),
        );
    return txId;
  }

  Future<void> addRefund(String transactionId, int amount) async {
    await db.into(db.refunds).insert(
          RefundsCompanion.insert(
            transactionId: transactionId,
            nomor: 'R-$transactionId',
            totalRefund: amount,
            metode: 'tunai',
            detail: '[]',
            alasan: 'test refund',
            userId: 'u1',
          ),
        );
  }

  test('openShift membuat shift aktif', () async {
    final shift = await open();
    expect((await repo.findActiveByDevice())?.id, shift.id);
  });

  test('tidak boleh 2 shift aktif', () async {
    await open();
    expect(() => open(), throwsA(isA<ShiftException>()));
  });

  test('kas sistem = awal + tunai - refund + in - out', () async {
    final shift = await open();
    final txId = await addCashSale(shift.id, 50000);
    await addRefund(txId, 10000);
    await repo.recordCashMovement(
      shiftId: shift.id,
      tipe: 'masuk',
      kategori: 'tambah_modal',
      jumlah: 20000,
      userId: 'u1',
      approved: true,
    );
    await repo.recordCashMovement(
      shiftId: shift.id,
      tipe: 'keluar',
      kategori: 'belanja_operasional',
      jumlah: 30000,
      userId: 'u1',
      approved: true,
    );

    expect(await repo.computeKasSistem(shift.id), 130000);
  });

  test('closeShift menyimpan kas sistem, fisik, dan selisih', () async {
    final shift = await open();
    await repo.closeShift(shiftId: shift.id, kasAkhir: 100000);

    final closed = await repo.findById(shift.id);
    expect(closed?.status, 'closed');
    expect(closed?.kasSistem, 100000);
    expect(closed?.kasAkhir, 100000);
    expect(closed?.selisih, 0);
    expect(await repo.findActiveByDevice(), equals(null));
  });

  test('selisih tanpa catatan ditolak', () async {
    final shift = await open();
    expect(
      () => repo.closeShift(shiftId: shift.id, kasAkhir: 110000),
      throwsA(isA<ShiftException>()),
    );
  });

  test('selisih negatif butuh approval', () async {
    final shift = await open();
    expect(
      () => repo.closeShift(shiftId: shift.id, kasAkhir: 90000, catatan: 'kurang sepuluh ribu', approved: false),
      throwsA(isA<ShiftException>()),
    );
    await repo.closeShift(
      shiftId: shift.id,
      kasAkhir: 90000,
      catatan: 'kurang sepuluh ribu',
      approved: true,
    );
    expect((await repo.findById(shift.id))?.selisih, -10000);
  });

  test('cash out melebihi kas sistem butuh approval', () async {
    final shift = await open(kasAwal: 10000);
    expect(
      () => repo.recordCashMovement(
        shiftId: shift.id,
        tipe: 'keluar',
        kategori: 'belanja_operasional',
        jumlah: 20000,
        userId: 'u1',
      ),
      throwsA(isA<ShiftException>()),
    );
    await repo.recordCashMovement(
      shiftId: shift.id,
      tipe: 'keluar',
      kategori: 'belanja_operasional',
      jumlah: 20000,
      userId: 'u1',
      approved: true,
    );
    expect(await repo.computeKasSistem(shift.id), -10000);
  });
}
