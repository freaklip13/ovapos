import 'dart:convert';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../../../core/db/database.dart';
import 'escpos_service.dart';
import 'print_data.dart';
import 'print_job_service.dart';
import 'printer_transport.dart';

class PrintResult {
  const PrintResult({
    required this.success,
    required this.processed,
    required this.failed,
    this.error,
  });

  final bool success;
  final int processed;
  final int failed;
  final String? error;
}

class PrintService {
  PrintService({
    required PrintJobService jobs,
    required EscPosService escpos,
    required PrinterTransport transport,
    required AppDatabase db,
  })  : _jobs = jobs,
        _escpos = escpos,
        _transport = transport,
        _db = db;

  final PrintJobService _jobs;
  final EscPosService _escpos;
  final PrinterTransport _transport;
  final AppDatabase _db;

  /// Proses antrean FIFO. Retry maksimal 3 percobaan per job dengan jeda
  /// 500 ms; setelah itu job ditandai failed dan antrean lanjut.
  Future<PrintResult> processQueue({PaperSize paper = PaperSize.mm58}) async {
    var processed = 0;
    var failed = 0;
    String? lastError;

    while (true) {
      final job = await _jobs.nextPending();
      if (job == null) {
        break;
      }

      await _jobs.markPrinting(job.id);
      var done = false;
      while (!done) {
        try {
          final bytes = await _renderJob(job, paper);
          await _transport.write(bytes);
          await _jobs.markPrinted(job.id);
          processed++;
          done = true;
        } catch (e) {
          lastError = e.toString();
          final canRetry = await _jobs.incrementAttempt(job.id, lastError);
          if (!canRetry) {
            await _jobs.markFailed(job.id, lastError);
            failed++;
            done = true;
          } else {
            await Future<void>.delayed(const Duration(milliseconds: 500));
          }
        }
      }
    }

    return PrintResult(
      success: failed == 0,
      processed: processed,
      failed: failed,
      error: lastError,
    );
  }

  Future<PrintResult> printReceipt(String transactionId, {PaperSize paper = PaperSize.mm58}) async {
    await _jobs.enqueue(
      tipe: 'struk',
      referensiId: transactionId,
      printerTujuan: 'pelanggan',
      payload: jsonEncode({'kind': 'struk', 'transaction_id': transactionId}),
    );
    return processQueue(paper: paper);
  }

  Future<PrintResult> printKitchen(String transactionId, {PaperSize paper = PaperSize.mm58}) async {
    await _jobs.enqueue(
      tipe: 'kitchen',
      referensiId: transactionId,
      printerTujuan: 'dapur',
      payload: jsonEncode({'kind': 'kitchen', 'transaction_id': transactionId}),
    );
    return processQueue(paper: paper);
  }

  Future<List<int>> _renderJob(PrintJob job, PaperSize paper) async {
    final payload = _decodePayload(job.payload);
    final kind = payload['kind'] as String? ?? job.tipe;
    if (kind == 'test') {
      return _escpos.generateTest(paper: paper);
    }

    final transactionId = payload['transaction_id'] as String?;
    if (transactionId == null) {
      throw StateError('Payload print job tanpa transaction_id.');
    }

    final tx = await (_db.select(_db.transactions)
          ..where((t) => t.id.equals(transactionId)))
        .getSingle();
    final items = await (_db.select(_db.transactionItems)
          ..where((t) => t.transactionId.equals(transactionId)))
        .get();
    final payments = await (_db.select(_db.payments)
          ..where((t) => t.transactionId.equals(transactionId)))
        .get();
    final settings = {
      for (final row in await _db.select(_db.settings).get()) row.key: row.value,
    };
    final kasir = (await (_db.select(_db.users)..where((t) => t.id.equals(tx.kasirId)))
            .getSingleOrNull())
        ?.nama ??
        tx.kasirId;
    final meja = tx.mejaId == null
        ? null
        : (await (_db.select(_db.diningTables)..where((t) => t.id.equals(tx.mejaId!)))
                .getSingleOrNull())
            ?.nama;
    final pelanggan = tx.pelangganId == null
        ? null
        : (await (_db.select(_db.customers)..where((t) => t.id.equals(tx.pelangganId!)))
                .getSingleOrNull())
            ?.nama;

    final modifierRows = await (_db.select(_db.transactionItemModifiers)
          ..where((t) => t.transactionItemId.isIn(items.map((e) => e.id).toList())))
        .get();

    if (kind == 'kitchen') {
      final productIds = items.map((e) => e.productId).toSet();
      final fnbIds = (await (_db.select(_db.products)
                ..where((t) => t.id.isIn(productIds)))
              .get())
          .where((p) => p.tipe == 'fnb')
          .map((p) => p.id)
          .toSet();
      return _escpos.generateKitchen(
        KitchenData(
          tipeOrderLabel: _orderLabel(tx.tipeOrder),
          mejaLabel: meja,
          sumberOrder: tx.sumberOrder,
          waktuLabel: _dateLabel(tx.createdAt),
          kasir: kasir,
          items: [
            for (final item in items.where((e) => fnbIds.contains(e.productId)))
              KitchenItem(
                nama: item.namaSnapshot,
                qty: item.qty,
                catatan: item.catatan,
                modifiers: [
                  for (final modifier in modifierRows.where((m) => m.transactionItemId == item.id))
                    modifier.namaSnapshot,
                ],
              ),
          ],
        ),
        paper: paper,
      );
    }

    final expectedExclusive =
        tx.subtotal - tx.diskonTransaksi + tx.service + tx.pajak + tx.pembulatan;
    return _escpos.generateStruk(
      ReceiptData(
        storeNama: settings['store.nama'] ?? 'OvaPOS',
        storeAlamat: settings['store.alamat'] ?? '',
        storeTelepon: settings['store.telepon'] ?? '',
        storeEmail: settings['store.email'] ?? '',
        storeNpwp: settings['store.npwp'] ?? '',
        nomor: tx.nomor,
        tanggalLabel: _dateLabel(tx.createdAt),
        kasir: kasir,
        tipeOrderLabel: _orderLabel(tx.tipeOrder),
        sumberOrder: tx.sumberOrder,
        mejaLabel: meja,
        items: [
          for (final item in items)
            ReceiptItem(
              nama: item.namaSnapshot,
              qty: item.qty,
              harga: item.hargaJual,
              subtotal: item.subtotal,
              catatan: item.catatan,
              modifiers: [
                for (final modifier in modifierRows.where((m) => m.transactionItemId == item.id))
                  modifier.namaSnapshot,
              ],
            ),
        ],
        diskon: _discounts(tx.diskonDetail),
        payments: [
          for (final payment in payments)
            ReceiptPayment(label: _capitalize(payment.metode), jumlah: payment.jumlah),
        ],
        subtotal: tx.subtotal,
        service: tx.service,
        pajak: tx.pajak,
        pembulatan: tx.pembulatan,
        total: tx.total,
        dibayar: tx.dibayar,
        kembalian: tx.kembalian,
        pelanggan: pelanggan,
        footer: settings['receipt.footer_text'],
        showCustomer: settings['receipt.show_customer'] == 'true',
        showQr: false,
        showNpwp: settings['receipt.show_npwp'] == 'true',
        showAlamat: settings['receipt.show_alamat'] != 'false',
        showTelepon: settings['receipt.show_telepon'] != 'false',
        showEmail: settings['receipt.show_email'] == 'true',
        taxInclusive: tx.pajak > 0 && tx.total != expectedExclusive,
        cashDrawer: settings['payment.cash_drawer_auto'] != 'false' &&
            payments.any((p) => p.metode == 'tunai'),
      ),
      paper: paper,
    );
  }

  Map<String, dynamic> _decodePayload(String payload) {
    try {
      final decoded = jsonDecode(payload);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } catch (_) {
      return const {};
    }
  }

  List<ReceiptDiscount> _discounts(String? detail) {
    if (detail == null) {
      return const [];
    }
    try {
      return [
        for (final entry in jsonDecode(detail) as List)
          ReceiptDiscount(
            label: (entry as Map<String, dynamic>)['label'] as String? ?? 'Diskon',
            nominal: (entry['nominal'] as num).toInt(),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  String _orderLabel(String tipe) => switch (tipe) {
        'dine_in' => 'Dine In',
        'take_away' => 'Take Away',
        'delivery' => 'Delivery',
        _ => 'Retail',
      };

  String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

  String _dateLabel(String iso) {
    final dt = DateTime.parse(iso).toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }
}
