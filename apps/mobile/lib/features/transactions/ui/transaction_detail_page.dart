import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/approval_dialog.dart';
import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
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
  List<Refund> _refunds = const [];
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
    final refunds = await repo.refundsFor(widget.transactionId);
    final kasir = tx == null ? null : await ref.read(authRepositoryProvider).getById(tx.kasirId);
    if (!mounted) return;
    setState(() {
      _tx = tx;
      _items = items;
      _payments = payments;
      _refunds = refunds;
      _kasir = kasir?.nama;
      _loading = false;
    });
  }

  String _date(String iso) {
    final dt = DateTime.parse(iso).toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Future<void> _reprint({bool kitchen = false}) async {
    final tx = _tx;
    if (tx == null) return;

    final settings = await ref.read(settingsRepositoryProvider).getAll();
    final printerId = settings[SettingsKeys.printerActiveId];
    if (printerId == null || printerId.isEmpty) {
      if (!mounted) return;
      final open = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Printer belum diatur'),
          content: const Text('Atur printer terlebih dahulu.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Buka Pengaturan')),
          ],
        ),
      );
      if (open == true && mounted) {
        context.push('/settings/printer');
      }
      return;
    }

    final printer = ref.read(printerConnectionProvider);
    if (!printer.isConnected) {
      try {
        await printer.connect(printerId).timeout(const Duration(seconds: 3));
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Printer terputus. Sambungkan di menu Printer.')),
          );
        }
        return;
      }
    }

    final paper = settings[SettingsKeys.printerPaperWidth] == '80' ? PaperSize.mm80 : PaperSize.mm58;
    final service = ref.read(printServiceProvider);
    final result = kitchen
        ? await service.printKitchen(tx.id, paper: paper)
        : await service.printReceipt(tx.id, paper: paper);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(result.success ? 'Terkirim ke printer.' : 'Cetak gagal: ${result.error ?? '-'}')),
    );
  }

  Future<void> _void() async {
    final tx = _tx;
    final user = ref.read(sessionProvider).user;
    if (tx == null || user == null) return;

    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Void Transaksi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${tx.nomor} · ${formatRupiah(tx.total)}'),
            const SizedBox(height: 8),
            TextField(
              controller: reason,
              maxLength: 200,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Alasan (10–200 karakter)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Void'),
          ),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (confirmed != true || !mounted) return;
    if (text.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alasan void wajib 10–200 karakter.')),
      );
      return;
    }

    var userId = user.id;
    if (ref.read(sessionProvider).roleName == 'kasir') {
      final approver = await requestManagerApproval(context, ref, action: 'Void transaksi');
      if (approver == null) return;
      userId = approver.id;
    }

    try {
      await ref.read(voidServiceProvider).voidTransaction(
            transactionId: tx.id,
            alasan: text,
            userId: userId,
          );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Transaksi di-void.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _openRefund() async {
    final tx = _tx;
    if (tx == null) return;
    final changed = await context.push<bool>('/transactions/refund/${tx.id}');
    if (changed == true) {
      await _load();
    }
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
          if (tx.status == 'void')
            Card(
              color: Colors.red.shade100,
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('Transaksi ini sudah di-void.'),
              ),
            ),
          if (tx.status == 'refund' || tx.status == 'partial_refund')
            Card(
              color: Colors.amber.shade100,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text('Transaksi ini sudah direfund (${tx.status}).'),
              ),
            ),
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
          if (_refunds.isNotEmpty) ...[
            const Divider(height: 24),
            const Text('Refund', style: TextStyle(fontWeight: FontWeight.bold)),
            for (final refund in _refunds)
              ListTile(
                dense: true,
                title: Text('${refund.nomor} · ${refund.metode}'),
                subtitle: Text(
                  '${formatRupiah(refund.totalRefund)} · terima barang: '
                  '${refund.terimaBarang ? 'ya' : 'tidak'}',
                ),
              ),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => _reprint(),
            icon: const Icon(CupertinoIcons.printer),
            label: const Text('Cetak Ulang Struk'),
          ),
          if (tx.tipeOrder != 'retail') ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _reprint(kitchen: true),
              // Tidak ada ikon restaurant di Cupertino; table terdekat.
              icon: const Icon(CupertinoIcons.table),
              label: const Text('Cetak Ulang Kitchen'),
            ),
          ],
          if (canVoid && tx.status == 'paid') ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _void,
              icon: const Icon(CupertinoIcons.xmark_circle),
              label: const Text('Void Transaksi'),
            ),
          ],
          if (ref.watch(sessionProvider.select((s) => s.permissions.contains('transaction.refund'))) &&
              (tx.status == 'paid' || tx.status == 'partial_refund')) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _openRefund,
              icon: const Icon(CupertinoIcons.arrow_uturn_left_circle),
              label: const Text('Refund'),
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
