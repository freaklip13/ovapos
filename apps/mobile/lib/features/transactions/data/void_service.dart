import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

class VoidException implements Exception {
  const VoidException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Void transaksi lunas selama shift transaksi masih open.
class VoidService {
  VoidService(this._db);

  final AppDatabase _db;

  Future<Transaction> voidTransaction({
    required String transactionId,
    required String alasan,
    required String userId,
  }) async {
    final reason = alasan.trim();
    if (reason.length < 10 || reason.length > 200) {
      throw const VoidException('Alasan void wajib 10–200 karakter.');
    }

    return _db.transaction(() async {
      final tx = await (_db.select(_db.transactions)..where((t) => t.id.equals(transactionId)))
          .getSingleOrNull();
      if (tx == null) {
        throw const VoidException('Transaksi tidak ditemukan.');
      }
      if (tx.status != 'paid') {
        throw const VoidException('Hanya transaksi lunas (paid) yang bisa di-void.');
      }
      final shiftId = tx.shiftId;
      if (shiftId == null) {
        throw const VoidException('Transaksi tidak memiliki shift.');
      }
      final shift = await (_db.select(_db.shifts)..where((t) => t.id.equals(shiftId)))
          .getSingleOrNull();
      if (shift == null || shift.status != 'open') {
        throw const VoidException('Transaksi dari shift yang sudah ditutup. Koreksi via refund.');
      }

      final items = await (_db.select(_db.transactionItems)
            ..where((t) => t.transactionId.equals(transactionId)))
          .get();

      for (final item in items) {
        final product = await (_db.select(_db.products)..where((t) => t.id.equals(item.productId)))
            .getSingleOrNull();
        if (product == null || !product.trackStock) {
          continue;
        }
        final sum = _db.stockMovements.qty.sum();
        final stockQuery = _db.selectOnly(_db.stockMovements)
          ..addColumns([sum])
          ..where(_db.stockMovements.productId.equals(item.productId));
        final before = (await stockQuery.getSingle()).read(sum) ?? 0;

        await _db.into(_db.stockMovements).insert(
              StockMovementsCompanion.insert(
                productId: item.productId,
                variantId: Value(item.variantId),
                tipe: 'void',
                qty: item.qty,
                qtySebelum: before,
                qtySesudah: before + item.qty,
                referensiTipe: const Value('transaction'),
                referensiId: Value(transactionId),
                userId: Value(userId),
                catatan: Value('Void ${tx.nomor}'),
              ),
            );
      }

      // BOM: kembalikan bahan baku yang terpotong saat transaksi.
      final consumedBahan = await (_db.select(_db.stockMovements)
            ..where((m) =>
                m.referensiTipe.equals('transaction') &
                m.referensiId.equals(transactionId) &
                m.tipe.equals('bahan_baku_terpakai')))
          .get();
      for (final movement in consumedBahan) {
        if (movement.qty >= 0) {
          continue;
        }
        final restoreQty = -movement.qty;
        final before = await _currentStock(movement.productId);
        await _db.into(_db.stockMovements).insert(
              StockMovementsCompanion.insert(
                productId: movement.productId,
                variantId: Value(movement.variantId),
                tipe: 'void',
                qty: restoreQty,
                qtySebelum: before,
                qtySesudah: before + restoreQty,
                referensiTipe: const Value('transaction'),
                referensiId: Value(transactionId),
                userId: Value(userId),
                catatan: Value('Void bahan ${tx.nomor}'),
              ),
            );
      }

      final voucherKode = _voucherKode(tx.diskonDetail);
      if (voucherKode != null) {
        final voucher = await (_db.select(_db.vouchers)
              ..where((t) => t.kode.equals(voucherKode.toUpperCase())))
            .getSingleOrNull();
        if (voucher != null && voucher.terpakai > 0) {
          await (_db.update(_db.vouchers)..where((t) => t.id.equals(voucher.id))).write(
            VouchersCompanion(terpakai: Value(voucher.terpakai - 1)),
          );
        }
      }

      if (tx.tipeOrder == 'dine_in' && tx.mejaId != null) {
        await (_db.update(_db.diningTables)
              ..where((t) => t.id.equals(tx.mejaId!) & t.status.equals('terisi')))
            .write(const DiningTablesCompanion(status: Value('kosong')));
      }

      final tunaiSum = _db.payments.jumlah.sum();
      final tunaiQuery = _db.selectOnly(_db.payments)
        ..addColumns([tunaiSum])
        ..where(_db.payments.transactionId.equals(transactionId) &
            _db.payments.metode.equals('tunai') &
            _db.payments.status.equals('sukses'));
      final tunai = (await tunaiQuery.getSingle()).read(tunaiSum) ?? 0;
      if (tunai > 0) {
        await _db.into(_db.cashMovements).insert(
              CashMovementsCompanion.insert(
                shiftId: shiftId,
                tipe: 'keluar',
                jumlah: tunai,
                catatan: Value('[void_refund] Void transaksi ${tx.nomor}'),
                userId: userId,
              ),
            );
      }

      final now = DateTime.now().toUtc().toIso8601String();
      await _db.into(_db.auditLogs).insert(
            AuditLogsCompanion.insert(
              userId: Value(userId),
              aksi: 'transaction.void',
              entitas: 'transactions',
              entitasId: transactionId,
              dataSebelum: Value(jsonEncode({
                'status': 'paid',
                'total': tx.total,
                'items_count': items.length,
              })),
              dataSesudah: Value(jsonEncode({'status': 'void'})),
              reason: Value(reason),
              perangkat: 'unknown',
              createdAt: Value(now),
            ),
          );

      await (_db.update(_db.transactions)..where((t) => t.id.equals(transactionId))).write(
        TransactionsCompanion(
          status: const Value('void'),
          catatan: Value('${tx.catatan ?? ''} [VOID: $reason]'.trim()),
          updatedAt: Value(now),
        ),
      );

      return (_db.select(_db.transactions)..where((t) => t.id.equals(transactionId))).getSingle();
    });
  }

  Future<int> _currentStock(String productId) async {
    final sum = _db.stockMovements.qty.sum();
    final query = _db.selectOnly(_db.stockMovements)
      ..addColumns([sum])
      ..where(_db.stockMovements.productId.equals(productId));
    final row = await query.getSingle();
    return row.read(sum) ?? 0;
  }

  String? _voucherKode(String? diskonDetail) {
    if (diskonDetail == null) {
      return null;
    }
    try {
      for (final entry in jsonDecode(diskonDetail) as List) {
        final map = entry as Map<String, dynamic>;
        if (map['tipe'] == 'voucher' && map['kode'] is String) {
          return map['kode'] as String;
        }
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}
