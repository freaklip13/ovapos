import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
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
    if (!mounted) return;
    setState(() {
      _tx = tx;
      _items = items;
      _payments = payments;
      _settings = settings;
      _kasir = kasir?.nama;
      _loading = false;
    });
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
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Printer akan tersedia di Sesi 3c.')),
            ),
            icon: const Icon(Icons.print),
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
