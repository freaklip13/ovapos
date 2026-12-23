import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';
import '../../transactions/data/transaction_number.dart';
import '../state/cart_state.dart';
import 'calculation_service.dart';
import 'payment_method.dart';

class CheckoutException implements Exception {
  CheckoutException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Checkout atomik: transaksi, item, payment, mutasi stok, dan meja dalam
/// satu transaksi DB. Diskon/pajak/split payment ditambahkan di Sesi 3b.
class CheckoutService {
  CheckoutService(this._db, this._numberService);

  final AppDatabase _db;
  final TransactionNumberService _numberService;

  /// Shift aktif untuk kasir, atau buat shift baru (placeholder 3a; UI
  /// buka/tutup shift penuh ada di Sesi 4).
  Future<String> ensureOpenShift(String kasirId) async {
    final open = await (_db.select(_db.shifts)
          ..where((t) => t.kasirId.equals(kasirId) & t.status.equals('open'))
          ..limit(1))
        .getSingleOrNull();
    if (open != null) {
      return open.id;
    }

    final id = newId();
    await _db.into(_db.shifts).insert(
          ShiftsCompanion.insert(
            id: Value(id),
            kasirId: kasirId,
            catatan: const Value('Auto-open (3a)'),
          ),
        );
    return id;
  }

  Future<Transaction> checkout({
    required CartState cart,
    required List<PaymentInput> payments,
    required String kasirId,
    required String shiftId,
    CalculationConfig config = const CalculationConfig(),
    int memberDiskonPersen = 0,
    bool allowDiscountAboveLimit = false,
    bool enqueueStruk = true,
    bool enqueueKitchen = false,
  }) async {
    if (cart.items.isEmpty) {
      throw CheckoutException('Keranjang masih kosong.', code: 'cart_empty');
    }
    if (cart.tipeOrder == 'dine_in' && cart.mejaId == null) {
      throw CheckoutException('Pilih meja untuk pesanan Dine In.', code: 'meja_required');
    }

    final calc = const CalculationService().compute(
      items: cart.items,
      config: config,
      diskonManualPersen: cart.diskonManualPersen,
      diskonManualNominal: cart.diskonManualNominal,
      voucherNominal: cart.voucherDiskon,
      memberDiskonPersen: memberDiskonPersen,
    );

    if (!allowDiscountAboveLimit &&
        config.exceedsDiscountLimit(
          persen: cart.diskonManualPersen,
          nominal: cart.diskonManualPersen > 0
              ? calc.diskonTransaksiManual
              : cart.diskonManualNominal,
        )) {
      throw CheckoutException(
        'Diskon melebihi batas kasir. Minta approval manager.',
        code: 'discount_limit',
      );
    }
    if (payments.isEmpty) {
      throw CheckoutException('Pilih minimal satu metode pembayaran.', code: 'payment_empty');
    }
    if (payments.length > 3) {
      throw CheckoutException('Maksimal 3 metode pembayaran.', code: 'too_many_payments');
    }

    var remaining = calc.total;
    var totalPaid = 0;
    for (var i = 0; i < payments.length; i++) {
      final payment = payments[i];
      if (payment.jumlah <= 0) {
        throw CheckoutException('Jumlah pembayaran harus lebih dari 0.', code: 'invalid_payment');
      }
      if (payment.method == PaymentMethod.tunai) {
        if (payment.jumlah >= remaining && i != payments.length - 1) {
          throw CheckoutException(
            'Pembayaran tunai melebihi sisa. Hapus pembayaran setelahnya.',
            code: 'cash_overpay_not_last',
          );
        }
      } else if (payment.jumlah > remaining) {
        throw CheckoutException(
          'Jumlah ${payment.method.label} melebihi tagihan.',
          code: 'non_cash_overpay',
        );
      }
      remaining -= payment.jumlah;
      totalPaid += payment.jumlah;
    }
    if (remaining > 0) {
      throw CheckoutException('Total pembayaran kurang dari tagihan.', code: 'insufficient_payment');
    }

    final metodeBayar = payments.length == 1 ? payments.single.method.kode : 'campuran';

    final transactionId = newId();
    final now = DateTime.now().toUtc().toIso8601String();

    return _db.transaction(() async {
      final nomor = await _numberService.nextNumber(_db);

      if (cart.voucherKode != null) {
        final voucher = await (_db.select(_db.vouchers)
              ..where((t) => t.kode.equals(cart.voucherKode!) & t.isActive.equals(true)))
            .getSingleOrNull();
        if (voucher == null) {
          throw CheckoutException('Voucher tidak valid.', code: 'voucher_invalid');
        }
        if (voucher.kuota != null && voucher.terpakai >= voucher.kuota!) {
          throw CheckoutException('Kuota voucher habis.', code: 'voucher_quota');
        }
        await (_db.update(_db.vouchers)..where((t) => t.id.equals(voucher.id))).write(
          VouchersCompanion(terpakai: Value(voucher.terpakai + 1)),
        );
      }

      await _db.into(_db.transactions).insert(
            TransactionsCompanion.insert(
              id: Value(transactionId),
              nomor: nomor,
              kasirId: kasirId,
              shiftId: Value(shiftId),
              pelangganId: Value(cart.pelangganId),
              tipeOrder: Value(cart.tipeOrder),
              mejaId: Value(cart.mejaId),
              sumberOrder: Value(cart.sumberOrder),
              status: const Value('paid'),
              subtotal: Value(calc.subtotal),
              diskonTransaksi: Value(
                calc.diskonTransaksiManual + calc.voucherDiscount + calc.memberDiscount,
              ),
              diskonDetail: Value(
                jsonEncode(calc.components.map((c) => c.toJson()).toList()),
              ),
              pajak: Value(calc.pajak),
              service: Value(calc.serviceCharge),
              pembulatan: Value(calc.pembulatan),
              total: Value(calc.total),
              dibayar: Value(totalPaid),
              kembalian: Value(totalPaid - calc.total),
              metodeBayar: Value(metodeBayar),
              catatan: Value(cart.catatanPesanan),
              waktuBayar: Value(now),
            ),
          );

      for (final item in cart.items) {
        await _db.into(_db.transactionItems).insert(
              TransactionItemsCompanion.insert(
                transactionId: transactionId,
                productId: item.productId,
                namaSnapshot: item.namaSnapshot,
                skuSnapshot: Value(item.skuSnapshot),
                qty: Value(item.qty),
                hargaJual: item.hargaJual,
                hargaModal: item.hargaModal,
                subtotal: item.subtotal,
                catatan: Value(item.catatan),
              ),
            );
      }

      for (final payment in payments) {
        await _db.into(_db.payments).insert(
              PaymentsCompanion.insert(
                transactionId: transactionId,
                metode: payment.method.kode,
                jumlah: payment.jumlah,
                referensi: Value(payment.referensi),
                status: const Value('sukses'),
                waktu: Value(now),
              ),
            );
      }

      for (final item in cart.items.where((item) => item.trackStock)) {
        final sum = _db.stockMovements.qty.sum();
        final query = _db.selectOnly(_db.stockMovements)
          ..addColumns([sum])
          ..where(_db.stockMovements.productId.equals(item.productId));
        final stockRow = await query.getSingle();
        final before = stockRow.read(sum) ?? 0;

        await _db.into(_db.stockMovements).insert(
              StockMovementsCompanion.insert(
                productId: item.productId,
                tipe: 'penjualan',
                qty: -item.qty,
                qtySebelum: before,
                qtySesudah: before - item.qty,
                referensiTipe: const Value('transaction'),
                referensiId: Value(transactionId),
                userId: Value(kasirId),
                catatan: Value('Penjualan $nomor'),
              ),
            );
      }

      if (cart.tipeOrder == 'dine_in' && cart.mejaId != null) {
        final table = await (_db.select(_db.diningTables)
              ..where((t) => t.id.equals(cart.mejaId!)))
            .getSingleOrNull();
        if (table == null) {
          throw CheckoutException('Meja tidak ditemukan.', code: 'meja_not_found');
        }
        if (table.status != 'kosong') {
          throw CheckoutException('Meja ${table.nama} sudah terisi.', code: 'meja_occupied');
        }
        await (_db.update(_db.diningTables)..where((t) => t.id.equals(cart.mejaId!)))
            .write(const DiningTablesCompanion(status: Value('terisi')));
      }

      if (enqueueStruk) {
        await _db.into(_db.printJobs).insert(
              PrintJobsCompanion.insert(
                tipe: 'struk',
                referensiId: Value(transactionId),
                printerTujuan: const Value('pelanggan'),
                payload: jsonEncode({'kind': 'struk', 'transaction_id': transactionId}),
              ),
            );
      }
      if (enqueueKitchen) {
        await _db.into(_db.printJobs).insert(
              PrintJobsCompanion.insert(
                tipe: 'kitchen',
                referensiId: Value(transactionId),
                printerTujuan: const Value('dapur'),
                payload: jsonEncode({'kind': 'kitchen', 'transaction_id': transactionId}),
              ),
            );
      }

      return (_db.select(_db.transactions)..where((t) => t.id.equals(transactionId))).getSingle();
    });
  }

  /// Kompatibilitas: pembayaran tunggal tunai.
  Future<Transaction> checkoutTunai({
    required CartState cart,
    required int dibayar,
    required String kasirId,
    required String shiftId,
    CalculationConfig config = const CalculationConfig(),
    int memberDiskonPersen = 0,
    bool allowDiscountAboveLimit = false,
  }) {
    return checkout(
      cart: cart,
      payments: [PaymentInput(method: PaymentMethod.tunai, jumlah: dibayar)],
      kasirId: kasirId,
      shiftId: shiftId,
      config: config,
      memberDiskonPersen: memberDiskonPersen,
      allowDiscountAboveLimit: allowDiscountAboveLimit,
    );
  }
}
