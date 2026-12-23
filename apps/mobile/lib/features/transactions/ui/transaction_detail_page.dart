import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';

class TransactionDetailPage extends ConsumerStatefulWidget {
  const TransactionDetailPage({super.key, required this.transactionId});

  final String transactionId;

  @override
  ConsumerState<TransactionDetailPage> createState() => _TransactionDetailPageState();
}

class _TransactionDetailPageState extends ConsumerState<TransactionDetailPage> {
  Transaction? _tx;
  List<TransactionItem> _items = const [];
  List<Payment> _payments = const [];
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
    final kasir = tx == null ? null : await ref.read(authRepositoryProvider).getById(tx.kasirId);
    if (!mounted) return;
    setState(() {
      _tx = tx;
      _items = items;
      _payments = payments;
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
    final canVoid = ref.watch(sessionProvider.select((s) => s.permissions.contains('transaction.void')));

    return Scaffold(
      appBar: AppBar(title: Text(tx.nomor)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(child: Text(_date(tx.createdAt), style: Theme.of(context).textTheme.titleMedium)),
              if (tx.metodeBayar == 'campuran') const Chip(label: Text('Campuran')),
              Chip(label: Text(tx.status)),
            ],
          ),
          const SizedBox(height: 8),
          Text('Kasir: ${_kasir ?? '-'}'),
          Text('Tipe: ${tx.tipeOrder} · Sumber: ${tx.sumberOrder}'),
          if (tx.mejaId != null) Text('Meja: ${tx.mejaId}'),
          const Divider(height: 24),
          for (final item in _items)
            ListTile(
              dense: true,
              title: Text(item.namaSnapshot),
              subtitle: Text('${item.qty} × ${formatRupiah(item.hargaJual)}'),
              trailing: Text(formatRupiah(item.subtotal)),
            ),
          const Divider(height: 24),
          _line('Subtotal', tx.subtotal),
          _line('Diskon', tx.diskonTransaksi),
          _line('Pajak', tx.pajak),
          _line('Service', tx.service),
          _line('Pembulatan', tx.pembulatan),
          _line('Total', tx.total, bold: true),
          const SizedBox(height: 8),
          for (final payment in _payments) _line(payment.metode, payment.jumlah),
          _line('Kembalian', tx.kembalian),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Cetak ulang tersedia di Sesi 3c.')),
            ),
            icon: const Icon(Icons.print),
            label: const Text('Cetak Ulang Struk'),
          ),
          if (canVoid) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Void tersedia di Sesi 4.')),
              ),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Void'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _line(String label, int value, {bool bold = false}) {
    final style = TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(formatRupiah(value), style: style),
        ],
      ),
    );
  }
}
