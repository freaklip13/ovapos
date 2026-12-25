import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';

class RefundItemInput {
  const RefundItemInput({
    required this.transactionItemId,
    required this.qty,
    required this.terimaBarang,
  });

  final String transactionItemId;
  final int qty;
  final bool terimaBarang;
}

class RefundException implements Exception {
  const RefundException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Refund proporsional (07): alokasi diskon, pajak, dan service mengikuti
/// porsi item; refund terakhir memakai sisa total transaksi.
class RefundService {
  RefundService(this._db);

  final AppDatabase _db;

  /// Preview proporsional untuk UI (belum memperhitungkan pembulatan
  /// refund penuh).
  int previewTotal({
    required Transaction tx,
    required List<TransactionItem> items,
    required List<RefundItemInput> inputs,
  }) {
    final byId = {for (final item in items) item.id: item};
    var total = 0;
    for (final input in inputs) {
      final item = byId[input.transactionItemId];
      if (item == null || input.qty <= 0) {
        continue;
      }
      final nilaiItem = item.subtotal * input.qty ~/ item.qty;
      final alokasiDiskon = tx.subtotal == 0 ? 0 : tx.diskonTransaksi * nilaiItem ~/ tx.subtotal;
      final netItem = nilaiItem - alokasiDiskon;
      final afterAllDiscounts = tx.subtotal - tx.diskonTransaksi;
      total += netItem +
          (afterAllDiscounts <= 0 ? 0 : tx.pajak * netItem ~/ afterAllDiscounts) +
          (afterAllDiscounts <= 0 ? 0 : tx.service * netItem ~/ afterAllDiscounts);
    }
    return total;
  }

  Future<Refund> refund({
    required String transactionId,
    required List<RefundItemInput> items,
    required String metode,
    required String alasan,
    required String userId,
  }) async {    final reason = alasan.trim();
    if (reason.length < 10 || reason.length > 200) {
      throw const RefundException('Alasan refund wajib 10–200 karakter.');
    }
    if (items.isEmpty) {
      throw const RefundException('Pilih minimal satu item untuk direfund.');
    }
    if (!const {'tunai', 'qris', 'transfer'}.contains(metode)) {
      throw const RefundException('Metode refund tidak valid.');
    }
    if (items.map((e) => e.terimaBarang).toSet().length > 1) {
      throw const RefundException('Item dengan terima barang berbeda harus direfund terpisah.');
    }

    return _db.transaction(() async {
      final tx = await (_db.select(_db.transactions)..where((t) => t.id.equals(transactionId)))
          .getSingleOrNull();
      if (tx == null) {
        throw const RefundException('Transaksi tidak ditemukan.');
      }
      if (tx.status != 'paid' && tx.status != 'partial_refund') {
        throw RefundException('Transaksi tidak dapat direfund (status ${tx.status}).');
      }

      final txItems = await (_db.select(_db.transactionItems)
            ..where((t) => t.transactionId.equals(transactionId)))
          .get();
      final byId = {for (final item in txItems) item.id: item};

      var proportionalTotal = 0;
      final detail = <Map<String, Object>>[];
      for (final input in items) {
        final item = byId[input.transactionItemId];
        if (item == null) {
          throw const RefundException('Item refund tidak ditemukan pada transaksi.');
        }
        final remaining = item.qty - item.qtyRefund;
        if (input.qty <= 0 || input.qty > remaining) {
          throw RefundException('Qty refund melebihi sisa (maks $remaining).');
        }

        final nilaiItem = item.subtotal * input.qty ~/ item.qty;
        final alokasiDiskon = tx.subtotal == 0 ? 0 : tx.diskonTransaksi * nilaiItem ~/ tx.subtotal;
        final netItem = nilaiItem - alokasiDiskon;
        final afterAllDiscounts = tx.subtotal - tx.diskonTransaksi;
        final alokasiPajak =
            afterAllDiscounts <= 0 ? 0 : tx.pajak * netItem ~/ afterAllDiscounts;
        final alokasiService =
            afterAllDiscounts <= 0 ? 0 : tx.service * netItem ~/ afterAllDiscounts;

        proportionalTotal += netItem + alokasiPajak + alokasiService;
        detail.add({
          'transaction_item_id': item.id,
          'qty': input.qty,
          'harga_modal': item.hargaModal,
        });
      }

      final priorSum = _db.refunds.totalRefund.sum();
      final priorQuery = _db.selectOnly(_db.refunds)
        ..addColumns([priorSum])
        ..where(_db.refunds.transactionId.equals(transactionId));
      final priorRefundTotal = (await priorQuery.getSingle()).read(priorSum) ?? 0;
      final priorCount =
          (await (_db.select(_db.refunds)..where((t) => t.transactionId.equals(transactionId))).get())
              .length;

      for (final input in items) {
        final item = byId[input.transactionItemId]!;
        await (_db.update(_db.transactionItems)..where((t) => t.id.equals(item.id))).write(
          TransactionItemsCompanion(qtyRefund: Value(item.qtyRefund + input.qty)),
        );
      }

      final updatedItems = await (_db.select(_db.transactionItems)
            ..where((t) => t.transactionId.equals(transactionId)))
          .get();
      final isFull = updatedItems.every((item) => item.qtyRefund == item.qty);
      final totalRefund = isFull ? tx.total - priorRefundTotal : proportionalTotal;
      if (totalRefund <= 0) {
        throw const RefundException('Tidak ada sisa nilai yang dapat direfund.');
      }

      final refundId = newId();
      final now = DateTime.now().toUtc().toIso8601String();
      await _db.into(_db.refunds).insert(
            RefundsCompanion.insert(
              id: Value(refundId),
              transactionId: transactionId,
              nomor: '${tx.nomor}-R${priorCount + 1}',
              totalRefund: totalRefund,
              metode: metode,
              terimaBarang: Value(items.first.terimaBarang),
              detail: jsonEncode(detail),
              alasan: reason,
              userId: userId,
              createdAt: Value(now),
            ),
          );

      if (items.first.terimaBarang) {
        for (final input in items) {
          final item = byId[input.transactionItemId]!;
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
                  tipe: 'retur_pelanggan',
                  qty: input.qty,
                  qtySebelum: before,
                  qtySesudah: before + input.qty,
                  referensiTipe: const Value('refund'),
                  referensiId: Value(refundId),
                  userId: Value(userId),
                  catatan: Value('Refund ${tx.nomor}'),
                ),
              );
        }

        // BOM: kembalikan stok bahan baku proporsional item yang diretur.
        final neededBahan = <String, int>{};
        for (final input in items) {
          final item = byId[input.transactionItemId]!;
          var recipes = await (_db.select(_db.productRecipes)
                ..where((r) =>
                    r.productId.equals(item.productId) &
                    (item.variantId == null
                        ? r.variantId.isNull()
                        : r.variantId.equals(item.variantId!))))
              .get();
          if (recipes.isEmpty && item.variantId != null) {
            recipes = await (_db.select(_db.productRecipes)
                  ..where((r) => r.productId.equals(item.productId) & r.variantId.isNull()))
                .get();
          }
          for (final recipe in recipes) {
            neededBahan.update(
              recipe.bahanId,
              (v) => v + recipe.qty * input.qty,
              ifAbsent: () => recipe.qty * input.qty,
            );
          }
        }
        for (final entry in neededBahan.entries) {
          final bahan = await (_db.select(_db.products)
                ..where((t) => t.id.equals(entry.key)))
              .getSingleOrNull();
          if (bahan == null || !bahan.trackStock) {
            continue;
          }
          final sum = _db.stockMovements.qty.sum();
          final stockQuery = _db.selectOnly(_db.stockMovements)
            ..addColumns([sum])
            ..where(_db.stockMovements.productId.equals(entry.key));
          final before = (await stockQuery.getSingle()).read(sum) ?? 0;
          await _db.into(_db.stockMovements).insert(
                StockMovementsCompanion.insert(
                  productId: entry.key,
                  tipe: 'retur_pelanggan',
                  qty: entry.value,
                  qtySebelum: before,
                  qtySesudah: before + entry.value,
                  referensiTipe: const Value('refund'),
                  referensiId: Value(refundId),
                  userId: Value(userId),
                  catatan: Value('Refund bahan ${tx.nomor}'),
                ),
              );
        }
      }

      final newStatus = isFull ? 'refund' : 'partial_refund';
      await (_db.update(_db.transactions)..where((t) => t.id.equals(transactionId))).write(
        TransactionsCompanion(status: Value(newStatus), updatedAt: Value(now)),
      );

      final shiftId = tx.shiftId;
      if (metode == 'tunai' && shiftId != null) {
        await _db.into(_db.cashMovements).insert(
              CashMovementsCompanion.insert(
                shiftId: shiftId,
                tipe: 'keluar',
                jumlah: totalRefund,
                catatan: Value('[refund] Refund ${tx.nomor}'),
                userId: userId,
              ),
            );
      }

      await _db.into(_db.auditLogs).insert(
            AuditLogsCompanion.insert(
              userId: Value(userId),
              aksi: 'transaction.refund',
              entitas: 'transactions',
              entitasId: transactionId,
              dataSebelum: Value(jsonEncode({'status': tx.status})),
              dataSesudah: Value(jsonEncode({
                'status': newStatus,
                'refund_id': refundId,
                'total_refund': totalRefund,
                'terima_barang': items.first.terimaBarang,
              })),
              reason: Value(reason),
              perangkat: 'unknown',
              createdAt: Value(now),
            ),
          );

      return (_db.select(_db.refunds)..where((t) => t.id.equals(refundId))).getSingle();
    });
  }
}
