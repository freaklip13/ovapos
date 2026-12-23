import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
import '../../auth/state/session_notifier.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider.select((s) => s.user));
    final permissions = ref.watch(sessionProvider.select((s) => s.permissions));
    final canProducts = permissions.contains('product.view');
    final canCategories = permissions.contains('category.manage');
    final canTransactions =
        permissions.contains('transaction.view.own') || permissions.contains('transaction.view.all');
    final canSettings = permissions.contains('settings.manage');
    final canShift = permissions.contains('shift.open');
    final canReports = permissions.contains('report.sales');
    final storeName = ref.watch(appSettingsProvider).valueOrNull?[SettingsKeys.storeNama] ?? 'OvaPOS';
    final activeShift = ref.watch(activeShiftProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('OvaPOS')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(storeName, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text('${user?.nama ?? ''} · ${ref.watch(sessionProvider).roleName ?? ''}'),
                const SizedBox(height: 8),
                if (activeShift == null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          const Expanded(child: Text('Belum buka shift')),
                          FilledButton(
                            onPressed: () async {
                              await context.push('/shift/open');
                              ref.invalidate(activeShiftProvider);
                            },
                            child: const Text('Buka Shift'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Chip(
                      avatar: Icon(Icons.check_circle, color: Colors.green, size: 18),
                      label: Text('Shift aktif'),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.push('/sales'),
                  icon: const Icon(Icons.point_of_sale),
                  label: const Text('Penjualan'),
                ),
                if (canTransactions) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/transactions'),
                    icon: const Icon(Icons.receipt_long),
                    label: const Text('Transaksi'),
                  ),
                ],
                if (canShift) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/shift'),
                    icon: const Icon(Icons.account_balance_wallet_outlined),
                    label: const Text('Shift & Kas'),
                  ),
                ],
                if (canReports) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/reports'),
                    icon: const Icon(Icons.bar_chart),
                    label: const Text('Laporan'),
                  ),
                ],
                if (canProducts) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/products'),
                    icon: const Icon(Icons.inventory_2_outlined),
                    label: const Text('Produk'),
                  ),
                ],
                if (canCategories) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/categories'),
                    icon: const Icon(Icons.category_outlined),
                    label: const Text('Kategori'),
                  ),
                ],
                if (canSettings) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/settings'),
                    icon: const Icon(Icons.settings_outlined),
                    label: const Text('Pengaturan'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/vouchers'),
                    icon: const Icon(Icons.confirmation_number_outlined),
                    label: const Text('Voucher'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/settings/payment'),
                    icon: const Icon(Icons.payments_outlined),
                    label: const Text('Pembayaran'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/settings/printer'),
                    icon: const Icon(Icons.print_outlined),
                    label: const Text('Printer'),
                  ),
                ],
                const SizedBox(height: 24),
                TextButton(
                  onPressed: () => context.push('/settings/change-pin'),
                  child: const Text('Ubah PIN'),
                ),
                TextButton(
                  onPressed: () async {
                    await ref.read(sessionProvider.notifier).logout();
                    if (context.mounted) {
                      context.go('/login');
                    }
                  },
                  child: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
