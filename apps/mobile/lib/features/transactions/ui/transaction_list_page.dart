import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';

class TransactionListPage extends ConsumerStatefulWidget {
  const TransactionListPage({super.key, this.initialFrom, this.initialTo});

  final String? initialFrom;
  final String? initialTo;

  @override
  ConsumerState<TransactionListPage> createState() => _TransactionListPageState();
}

class _TransactionListPageState extends ConsumerState<TransactionListPage> {
  List<Transaction> _rows = const [];
  Map<String, String> _userNames = const {};
  int _days = 0;
  bool _showVoid = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final now = DateTime.now();
    final customFrom = widget.initialFrom == null ? null : DateTime.tryParse(widget.initialFrom!);
    final customTo = widget.initialTo == null ? null : DateTime.tryParse(widget.initialTo!);
    final from = customFrom ??
        (_days == 0 ? DateTime(now.year, now.month, now.day) : now.subtract(Duration(days: _days)));
    final to = customTo == null
        ? now
        : DateTime(customTo.year, customTo.month, customTo.day, 23, 59, 59);
    final rows = await ref.read(transactionRepositoryProvider).listByDateRange(from, to);
    final users = await ref.read(authRepositoryProvider).listUsers(activeOnly: false);
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _userNames = {for (final user in users) user.id: user.nama};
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
    final rows = _showVoid ? _rows : _rows.where((r) => r.status != 'void').toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Transaksi')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 8,
              children: [
                for (final entry in const {0: 'Hari ini', 7: '7 hari', 30: '30 hari'}.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _days == entry.key,
                    onSelected: (_) {
                      setState(() => _days = entry.key);
                      _load();
                    },
                  ),
                FilterChip(
                  label: const Text('Tampilkan void'),
                  selected: _showVoid,
                  onSelected: (value) => setState(() => _showVoid = value),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _rows.isEmpty
                    ? const Center(child: Text('Belum ada transaksi.'))
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          itemCount: rows.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final tx = rows[index];
                            final (label, color) = switch (tx.status) {
                              'void' => ('VOID', Colors.red),
                              'refund' => ('REFUND', Colors.orange),
                              'partial_refund' => ('PARTIAL REFUND', Colors.orange),
                              _ => ('PAID', Colors.green),
                            };
                            return ListTile(
                              title: Text(tx.nomor),
                              subtitle: Text(
                                '${_date(tx.createdAt)} · ${_userNames[tx.kasirId] ?? '-'}\n'
                                '${tx.tipeOrder} · ${tx.sumberOrder} · ${tx.metodeBayar}',
                              ),
                              isThreeLine: true,
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    formatRupiah(tx.total),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                  Text(
                                    label,
                                    style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                              onTap: () => context.push('/transactions/detail/${tx.id}'),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
