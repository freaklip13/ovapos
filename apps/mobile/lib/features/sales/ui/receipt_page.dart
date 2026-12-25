import 'dart:convert';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/utils/money_formatter.dart';
import '../state/cart_notifier.dart';

class ReceiptPage extends ConsumerStatefulWidget {
  const ReceiptPage({super.key, required this.transactionId});

  final String transactionId;

  @override
  ConsumerState<ReceiptPage> createState() => _ReceiptPageState();
}

class _ReceiptPageState extends ConsumerState<ReceiptPage> {
  Transaction? _tx;
  List<TransactionItem> _items = const [];
  List<Payment> _payments = const [];
  Map<String, String> _settings = const {};
  String? _kasir;
  bool _loading = true;
  bool _printing = false;
  bool _autoPrintDone = false;
  int _failedJobs = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(transactionRepositoryProvider);
    final tx = await repo.getById(widget.transactionId);
    final items = await repo.itemsFor(widget.transactionId);
    final payments = await repo.paymentsFor(widget.transactionId);
    final settings = await ref.read(settingsRepositoryProvider).getAll();
    final kasir = tx == null ? null : await ref.read(authRepositoryProvider).getById(tx.kasirId);
    final failed = (await ref.read(printJobServiceProvider).failedForReference(widget.transactionId)).length;
    if (!mounted) return;
    setState(() {
      _tx = tx;
      _items = items;
      _payments = payments;
      _settings = settings;
      _kasir = kasir?.nama;
      _failedJobs = failed;
      _loading = false;
    });
    if (!_autoPrintDone) {
      _autoPrintDone = true;
      await _autoPrintIfEnabled();
    }
  }

  PaperSize get _paper =>
      _settings[SettingsKeys.printerPaperWidth] == '80' ? PaperSize.mm80 : PaperSize.mm58;

  Future<void> _autoPrintIfEnabled() async {
    final printerId = _settings[SettingsKeys.printerActiveId];
    if (_settings[SettingsKeys.printerAutoPrintStruk] == 'false' ||
        printerId == null ||
        printerId.isEmpty) {
      return;
    }
    await _printReceipt();
  }

  Future<bool> _ensurePrinterConnected() async {
    final printer = ref.read(printerConnectionProvider);
    final printerId = _settings[SettingsKeys.printerActiveId];
    if (printerId == null || printerId.isEmpty) {
      final open = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Printer belum diatur'),
          content: const Text('Atur printer terlebih dahulu untuk mencetak struk.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Buka Pengaturan')),
          ],
        ),
      );
      if (open == true && mounted) {
        context.push('/settings/printer');
      }
      return false;
    }
    if (printer.isConnected) {
      return true;
    }

    try {
      await printer.connect(printerId).timeout(const Duration(seconds: 3));
      return printer.isConnected;
    } catch (_) {
      if (!mounted) return false;
      final retry = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Printer terputus'),
          content: const Text('Coba sambungkan ulang printer?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Coba Connect')),
          ],
        ),
      );
      if (retry != true) return false;
      try {
        await printer.connect(printerId);
        return printer.isConnected;
      } catch (_) {
        return false;
      }
    }
  }

  Future<void> _printReceipt() async {
    if (_printing) return;
    setState(() => _printing = true);
    try {
      if (!await _ensurePrinterConnected()) {
        return;
      }
      final result = await ref.read(printServiceProvider).processQueue(paper: _paper);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.success ? 'Struk tercetak.' : 'Cetak gagal: ${result.error ?? 'printer error'}'),
        ),
      );
      final failed = (await ref.read(printJobServiceProvider).failedForReference(widget.transactionId)).length;
      if (mounted) setState(() => _failedJobs = failed);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cetak gagal: $e')));
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _retryFailed() async {
    await ref.read(printJobServiceProvider).retryFailedForReference(widget.transactionId);
    await _printReceipt();
  }

  Future<void> _skipFailed() async {
    await ref.read(printJobServiceProvider).skipFailedForReference(widget.transactionId);
    if (mounted) setState(() => _failedJobs = 0);
  }

  String _date(String iso) {
    final dt = DateTime.parse(iso).toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final tx = _tx;
    if (tx == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Transaksi tidak ditemukan.')));
    }

    final components = <Map<String, dynamic>>[];
    if (tx.diskonDetail != null) {
      try {
        components.addAll((jsonDecode(tx.diskonDetail!) as List).cast<Map<String, dynamic>>());
      } catch (_) {
        // Abaikan detail diskon yang tidak valid; nominal header tetap tampil.
      }
    }
    final expectedExclusive =
        tx.subtotal - tx.diskonTransaksi + tx.service + tx.pajak + tx.pembulatan;
    final taxInclusive = tx.pajak > 0 && tx.total != expectedExclusive;

    return Scaffold(
      appBar: AppBar(title: const Text('Struk')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: Container(
              width: 360,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: DefaultTextStyle(
                style: const TextStyle(color: Colors.black, fontFamily: 'monospace', fontSize: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _settings['store.nama'] ?? 'OvaPOS',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    if (_settings['store.alamat']?.isNotEmpty ?? false)
                      Text(_settings['store.alamat']!, textAlign: TextAlign.center),
                    if (_settings['store.telepon']?.isNotEmpty ?? false)
                      Text('Telp ${_settings['store.telepon']}', textAlign: TextAlign.center),
                    const Divider(color: Colors.black),
                    Text('No: ${tx.nomor}'),
                    Text(_date(tx.createdAt)),
                    Text('Kasir: ${_kasir ?? '-'}'),
                    Text('Order: ${tx.tipeOrder}'),
                    const Divider(color: Colors.black),
                    for (final item in _items) ...[
                      Text(item.namaSnapshot),
                      Row(
                        children: [
                          Expanded(child: Text('${item.qty} x ${formatRupiah(item.hargaJual)}')),
                          Text(formatRupiah(item.subtotal)),
                        ],
                      ),
                    ],
                    const Divider(color: Colors.black),
                    _line('Subtotal', tx.subtotal),
                    for (final component in components)
                      _line(
                        component['label'] as String? ?? component['tipe'] as String? ?? 'Diskon',
                        -(component['nominal'] as num).toInt(),
                      ),
                    if (components.isEmpty && tx.diskonTransaksi != 0)
                      _line('Diskon', -tx.diskonTransaksi),
                    if (tx.service != 0) _line('Service', tx.service),
                    if (tx.pajak != 0) _line(taxInclusive ? 'Termasuk pajak' : 'Pajak', tx.pajak),
                    if (tx.pembulatan != 0) _line('Pembulatan', tx.pembulatan),
                    _line('TOTAL', tx.total, bold: true),
                    const SizedBox(height: 4),
                    for (final payment in _payments)
                      _line(payment.metode, payment.jumlah),
                    _line('Dibayar', tx.dibayar),
                    _line('Kembalian', tx.kembalian),
                    const Divider(color: Colors.black),
                    if (_settings['receipt.footer_text']?.isNotEmpty ?? false)
                      Text(_settings['receipt.footer_text']!, textAlign: TextAlign.center),
                    const Text('Terima kasih', textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
          ),
          if (_failedJobs > 0) ...[
            Card(
              color: Colors.amber.shade100,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Text('$_failedJobs struk gagal dicetak'),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(onPressed: _skipFailed, child: const Text('Lewati')),
                        FilledButton(onPressed: _retryFailed, child: const Text('Coba Lagi')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _printing ? null : _printReceipt,
            icon: _printing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(CupertinoIcons.printer),
            label: const Text('Cetak Struk'),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              ref.read(cartProvider.notifier).clear();
              context.go('/sales');
            },
            child: const Text('Transaksi Baru'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.go('/transactions'),
            child: const Text('Lihat di Riwayat'),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, int value, {bool bold = false}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Row(
      children: [
        Expanded(child: Text(label, style: style)),
        Text(formatRupiah(value), style: style),
      ],
    );
  }
}
