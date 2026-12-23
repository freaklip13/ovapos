import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';

class ShiftException implements Exception {
  const ShiftException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Satu shift aktif per perangkat (docs/11-shift-cash.md).
class ShiftRepository {
  ShiftRepository(this._db);

  final AppDatabase _db;

  Future<Shift?> findActiveByDevice() {
    return (_db.select(_db.shifts)
          ..where((t) => t.status.equals('open'))
          ..orderBy([(t) => OrderingTerm.desc(t.dibukaAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<Shift?> findById(String id) {
    return (_db.select(_db.shifts)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<List<Shift>> listClosedByDateRange(DateTime from, DateTime to) {
    return (_db.select(_db.shifts)
          ..where((t) =>
              t.status.equals('closed') &
              t.dibukaAt.isBiggerOrEqualValue(from.toUtc().toIso8601String()) &
              t.dibukaAt.isSmallerOrEqualValue(to.toUtc().toIso8601String()))
          ..orderBy([(t) => OrderingTerm.desc(t.dibukaAt)]))
        .get();
  }

  Future<Shift> openShift({
    required String kasirId,
    required int kasAwal,
    String? catatan,
  }) {
    if (kasAwal < 0) {
      throw const ShiftException('Kas awal tidak boleh negatif.');
    }
    return _db.transaction(() async {
      final active = await findActiveByDevice();
      if (active != null) {
        throw const ShiftException('Masih ada shift aktif. Tutup shift terlebih dahulu.');
      }
      final id = newId();
      await _db.into(_db.shifts).insert(
            ShiftsCompanion.insert(
              id: Value(id),
              kasirId: kasirId,
              kasAwal: Value(kasAwal),
              catatan: Value(catatan),
            ),
          );
      return (_db.select(_db.shifts)..where((t) => t.id.equals(id))).getSingle();
    });
  }

  /// kas sistem = kas awal + tunai masuk − refund tunai + cash in − cash out.
  Future<int> computeKasSistem(String shiftId) async {
    final shift = await findById(shiftId);
    if (shift == null) {
      throw const ShiftException('Shift tidak ditemukan.');
    }

    final paymentSum = _db.payments.jumlah.sum();
    final paymentQuery = _db.selectOnly(_db.payments).join([
      innerJoin(_db.transactions, _db.transactions.id.equalsExp(_db.payments.transactionId)),
    ])
      ..addColumns([paymentSum])
      ..where(
        _db.payments.metode.equals('tunai') &
            _db.payments.status.equals('sukses') &
            _db.transactions.shiftId.equals(shiftId) &
            _db.transactions.status.isIn(['paid', 'partial_refund']) &
            _db.transactions.deletedAt.isNull(),
      );
    final tunaiMasuk = (await paymentQuery.getSingle()).read(paymentSum) ?? 0;

    final refundSum = _db.refunds.totalRefund.sum();
    final refundQuery = _db.selectOnly(_db.refunds).join([
      innerJoin(_db.transactions, _db.transactions.id.equalsExp(_db.refunds.transactionId)),
    ])
      ..addColumns([refundSum])
      ..where(_db.refunds.metode.equals('tunai') & _db.transactions.shiftId.equals(shiftId));
    final refundTunai = (await refundQuery.getSingle()).read(refundSum) ?? 0;

    final cashInSum = _db.cashMovements.jumlah.sum();
    final cashInQuery = _db.selectOnly(_db.cashMovements)
      ..addColumns([cashInSum])
      ..where(_db.cashMovements.shiftId.equals(shiftId) & _db.cashMovements.tipe.equals('masuk'));
    final cashIn = (await cashInQuery.getSingle()).read(cashInSum) ?? 0;

    final cashOutSum = _db.cashMovements.jumlah.sum();
    final cashOutQuery = _db.selectOnly(_db.cashMovements)
      ..addColumns([cashOutSum])
      ..where(_db.cashMovements.shiftId.equals(shiftId) &
          _db.cashMovements.tipe.isIn(['keluar', 'setor']));
    final cashOut = (await cashOutQuery.getSingle()).read(cashOutSum) ?? 0;

    return shift.kasAwal + tunaiMasuk - refundTunai + cashIn - cashOut;
  }

  Future<void> closeShift({
    required String shiftId,
    required int kasAkhir,
    String? catatan,
    bool approved = false,
    int selisihThreshold = 50000,
  }) {
    if (kasAkhir < 0) {
      throw const ShiftException('Kas fisik tidak boleh negatif.');
    }
    return _db.transaction(() async {
      final shift = await findById(shiftId);
      if (shift == null || shift.status != 'open') {
        throw const ShiftException('Shift tidak aktif.');
      }

      final kasSistem = await computeKasSistem(shiftId);
      final selisih = kasAkhir - kasSistem;
      final note = catatan?.trim() ?? '';

      if (selisih != 0 && note.length < 10) {
        throw const ShiftException('Catatan wajib (10–200 karakter) bila ada selisih.');
      }
      if ((selisih < 0 || selisih.abs() > selisihThreshold) && !approved) {
        throw const ShiftException('Selisih kas butuh approval PIN manager.');
      }

      final now = DateTime.now().toUtc().toIso8601String();
      await (_db.update(_db.shifts)..where((t) => t.id.equals(shiftId))).write(
        ShiftsCompanion(
          ditutupAt: Value(now),
          kasSistem: Value(kasSistem),
          kasAkhir: Value(kasAkhir),
          selisih: Value(selisih),
          status: const Value('closed'),
          catatan: Value(note.isEmpty ? shift.catatan : note),
          updatedAt: Value(now),
        ),
      );
    });
  }

  Future<void> recordCashMovement({
    required String shiftId,
    required String tipe,
    required String kategori,
    required int jumlah,
    required String userId,
    String? catatan,
    bool approved = false,
  }) async {
    if (jumlah <= 0) {
      throw const ShiftException('Jumlah harus lebih dari 0.');
    }
    final shift = await findById(shiftId);
    if (shift == null || shift.status != 'open') {
      throw const ShiftException('Shift tidak aktif.');
    }
    if (kategori == 'lain_lain' && (catatan == null || catatan.trim().isEmpty)) {
      throw const ShiftException('Catatan wajib untuk kategori lain-lain.');
    }
    if (tipe != 'masuk' && !approved) {
      final kasSistem = await computeKasSistem(shiftId);
      if (jumlah > kasSistem) {
        throw const ShiftException('Kas keluar melebihi kas sistem. Butuh approval manager.');
      }
    }

    final note = '[$kategori] ${catatan?.trim() ?? ''}'.trim();
    await _db.into(_db.cashMovements).insert(
          CashMovementsCompanion.insert(
            shiftId: shiftId,
            tipe: tipe,
            jumlah: jumlah,
            catatan: Value(note),
            userId: userId,
          ),
        );
  }
}
