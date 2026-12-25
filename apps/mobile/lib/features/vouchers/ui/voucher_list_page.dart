import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../data/voucher_repository.dart';

class VoucherListPage extends ConsumerStatefulWidget {
  const VoucherListPage({super.key});

  @override
  ConsumerState<VoucherListPage> createState() => _VoucherListPageState();
}

class _VoucherListPageState extends ConsumerState<VoucherListPage> {
  List<VoucherDetail> _rows = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await ref.read(voucherRepositoryProvider).list(activeOnly: false);
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Voucher')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final changed = await context.push<bool>('/vouchers/new');
          if (changed == true) await _load();
        },
        icon: const Icon(CupertinoIcons.add),
        label: const Text('Voucher'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
              ? const Center(child: Text('Belum ada voucher.'))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final row = _rows[index];
                      final voucher = row.voucher;
                      final discount = row.discount;
                      return ListTile(
                        title: Text(voucher.kode),
                        subtitle: Text(
                          '${discount.nama} · '
                          '${discount.tipe == 'persen' ? '${discount.nilai / 100}%' : formatRupiah(discount.nilai)}'
                          '\nKuota: ${voucher.kuota == null ? 'unlimited' : '${voucher.terpakai}/${voucher.kuota}'}',
                        ),
                        isThreeLine: true,
                        leading: Icon(
                          CupertinoIcons.ticket,
                          color: voucher.isActive ? Colors.green : Colors.grey,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(CupertinoIcons.pencil),
                              onPressed: () async {
                                final changed =
                                    await context.push<bool>('/vouchers/edit/${voucher.id}');
                                if (changed == true) await _load();
                              },
                            ),
                            IconButton(
                              icon: const Icon(CupertinoIcons.delete),
                              onPressed: voucher.isActive
                                  ? () async {
                                      final ok = await showDialog<bool>(
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: Text('Nonaktifkan voucher ${voucher.kode}?'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(context, false),
                                              child: const Text('Batal'),
                                            ),
                                            FilledButton(
                                              onPressed: () => Navigator.pop(context, true),
                                              child: const Text('Nonaktifkan'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (ok == true) {
                                        await ref.read(voucherRepositoryProvider).deactivate(voucher.id);
                                        await _load();
                                      }
                                    }
                                  : null,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
    );
  }
}
