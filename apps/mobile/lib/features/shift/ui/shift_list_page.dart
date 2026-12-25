import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';

class ShiftListPage extends ConsumerStatefulWidget {
  const ShiftListPage({super.key});

  @override
  ConsumerState<ShiftListPage> createState() => _ShiftListPageState();
}

class _ShiftListPageState extends ConsumerState<ShiftListPage> {
  Shift? _active;
  int _kasSistem = 0;
  List<Shift> _history = const [];
  Map<String, String> _userNames = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(shiftRepositoryProvider);
    final active = await repo.findActiveByDevice();
    final kasSistem = active == null ? 0 : await repo.computeKasSistem(active.id);
    final now = DateTime.now();
    final history = await repo.listClosedByDateRange(now.subtract(const Duration(days: 30)), now);
    final users = await ref.read(authRepositoryProvider).listUsers(activeOnly: false);
    if (!mounted) return;
    setState(() {
      _active = active;
      _kasSistem = kasSistem;
      _history = history;
      _userNames = {for (final u in users) u.id: u.nama};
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
    final permissions = ref.watch(sessionProvider.select((s) => s.permissions));
    final canOpen = permissions.contains('shift.open');
    final canClose = permissions.contains('shift.close');
    final canCash = permissions.contains('cash.movement');

    return Scaffold(
      appBar: AppBar(title: const Text('Shift & Kas')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  if (_active == null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            const Text('Tidak ada shift aktif.'),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: canOpen
                                  ? () => context.push('/shift/open').then((_) => _load())
                                  : null,
                              icon: const Icon(CupertinoIcons.play_arrow),
                              label: const Text('Buka Shift'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(CupertinoIcons.checkmark_circle_fill, color: Colors.green),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Shift aktif · ${_userNames[_active!.kasirId] ?? _active!.kasirId}',
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text('Dibuka: ${_date(_active!.dibukaAt)}'),
                            Text('Kas awal: ${formatRupiah(_active!.kasAwal)}'),
                            Text('Kas sistem: ${formatRupiah(_kasSistem)}'),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                FilledButton.tonal(
                                  onPressed: canClose
                                      ? () => context.push('/shift/close').then((_) => _load())
                                      : null,
                                  child: const Text('Tutup Shift'),
                                ),
                                OutlinedButton(
                                  onPressed: canCash
                                      ? () => context.push('/shift/cash-movement').then((_) => _load())
                                      : null,
                                  child: const Text('Cash In/Out'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Divider(height: 24),
                  Text('Riwayat 30 hari', style: Theme.of(context).textTheme.titleMedium),
                  if (_history.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada shift tertutup.'),
                    ),
                  for (final shift in _history)
                    ListTile(
                      dense: true,
                      title: Text('${_userNames[shift.kasirId] ?? shift.kasirId} · ${_date(shift.dibukaAt)}'),
                      subtitle: Text(
                        'Sistem ${formatRupiah(shift.kasSistem ?? 0)} · Fisik ${formatRupiah(shift.kasAkhir ?? 0)}',
                      ),
                      trailing: Chip(
                        label: Text(formatRupiah(shift.selisih ?? 0)),
                        backgroundColor: (shift.selisih ?? 0) == 0
                            ? Colors.green.shade100
                            : Colors.red.shade100,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
