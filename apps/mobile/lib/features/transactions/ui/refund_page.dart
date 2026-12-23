import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/approval_dialog.dart';
import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/refund_service.dart';

class RefundPage extends ConsumerStatefulWidget {
  const RefundPage({super.key, required this.transactionId});

  final String transactionId;

  @override
  ConsumerState<RefundPage> createState() => _RefundPageState();
}

class _RefundPageState extends ConsumerState<RefundPage> {
  Transaction? _tx;
  List<TransactionItem> _items = const [];
  List<Refund> _refunds = const [];
  final Map<String, TextEditingController> _qty = {};
  final Set<String> _selected = {};
  final Map<String, bool> _terima = {};
  final _alasan = TextEditingController();
  String _metode = 'tunai';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in _qty.values) {
      controller.dispose();
    }
    _alasan.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(transactionRepositoryProvider);
    final tx = await repo.getById(widget.transactionId);
    final items = await repo.itemsFor(widget.transactionId);
    final refunds = await repo.refundsFor(widget.transactionId);
    if (!mounted) return;
    for (final item in items) {
      _qty[item.id] = TextEditingController(text: '${item.qty - item.qtyRefund}');
      _terima[item.id] = true;
    }
    setState(() {
      _tx = tx;
      _items = items;
      _refunds = refunds;
      _loading = false;
    });
  }

  List<RefundItemInput> get _inputs => [
        for (final item in _items.where((i) => _selected.contains(i.id)))
          if ((int.tryParse(_qty[item.id]?.text ?? '') ?? 0) > 0)
            RefundItemInput(
              transactionItemId: item.id,
              qty: int.tryParse(_qty[item.id]!.text)!,
              terimaBarang: _terima[item.id] ?? true,
            ),
      ];

  int get _preview {
    final tx = _tx;
    if (tx == null) return 0;
    return ref.read(refundServiceProvider).previewTotal(tx: tx, items: _items, inputs: _inputs);
  }

  Future<void> _submit() async {
    final tx = _tx;
    final user = ref.read(sessionProvider).user;
    if (tx == null || user == null) return;
    final inputs = _inputs;
    if (inputs.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pilih item dan qty refund.')));
      return;
    }
    if (_alasan.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Alasan wajib 10–200 karakter.')));
      return;
    }
    if (inputs.map((e) => e.terimaBarang).toSet().length > 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Item dengan terima barang berbeda harus direfund terpisah.')),
      );
      return;
    }

    var approverId = user.id;
    final role = ref.read(sessionProvider).roleName;
    if (role == 'kasir') {
      final approver = await requestManagerApproval(context, ref, action: 'Refund transaksi');
      if (approver == null) return;
      approverId = approver.id;
    }

    setState(() => _saving = true);
    try {
      await ref.read(refundServiceProvider).refund(
            transactionId: tx.id,
            items: inputs,
            metode: _metode,
            alasan: _alasan.text.trim(),
            userId: approverId,
          );
      if (mounted) Navigator.pop(context, true);
    } on RefundException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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

    return Scaffold(
      appBar: AppBar(title: const Text('Refund')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(tx.nomor, style: Theme.of(context).textTheme.titleMedium),
          Text('Total transaksi: ${formatRupiah(tx.total)}'),
          if (_refunds.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final refund in _refunds)
              Text(
                'Refund ${refund.nomor}: ${formatRupiah(refund.totalRefund)} (${refund.metode})',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
          const Divider(height: 24),
          const Text('Pilih item', style: TextStyle(fontWeight: FontWeight.bold)),
          for (final item in _items)
            Card(
              child: Column(
                children: [
                  CheckboxListTile(
                    value: _selected.contains(item.id),
                    onChanged: item.qtyRefund >= item.qty
                        ? null
                        : (value) => setState(() {
                              if (value == true) {
                                _selected.add(item.id);
                              } else {
                                _selected.remove(item.id);
                              }
                            }),
                    title: Text(item.namaSnapshot),
                    subtitle: Text(
                      '${item.qty} × ${formatRupiah(item.hargaJual)} · '
                      'sudah refund ${item.qtyRefund}/${item.qty}',
                    ),
                  ),
                  if (_selected.contains(item.id))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 90,
                            child: TextField(
                              controller: _qty[item.id],
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                labelText: 'Qty',
                                helperText: 'maks ${item.qty - item.qtyRefund}',
                                border: const OutlineInputBorder(),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(child: Text('Terima barang')),
                          Switch(
                            value: _terima[item.id] ?? true,
                            onChanged: (value) => setState(() => _terima[item.id] = value),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Preview refund: ${formatRupiah(_preview)}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('Metode refund'),
          Wrap(
            spacing: 8,
            children: [
              for (final metode in const ['tunai', 'qris', 'transfer'])
                ChoiceChip(
                  label: Text(metode),
                  selected: _metode == metode,
                  onSelected: (_) => setState(() => _metode = metode),
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _alasan,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Alasan', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Refund'),
            ),
          ),
        ],
      ),
    );
  }
}
