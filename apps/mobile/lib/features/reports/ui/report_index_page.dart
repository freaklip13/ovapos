import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ReportIndexPage extends StatelessWidget {
  const ReportIndexPage({super.key});

  @override
  Widget build(BuildContext context) {
    final pendingColor = Theme.of(context).disabledColor;

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          const _SectionHeader('Ringkasan'),
          _item(context, Icons.dashboard_outlined, 'Dashboard', '/dashboard'),
          const _SectionHeader('Penjualan'),
          _item(context, Icons.receipt_long_outlined, 'Laporan Penjualan', '/reports/sales'),
          _item(context, Icons.trending_up, 'Laporan Laba', '/reports/profit'),
          _item(context, Icons.inventory_2_outlined, 'Laporan Produk', '/reports/products'),
          _item(context, Icons.receipt_outlined, 'Laporan Pajak', '/reports/tax'),
          const _SectionHeader('Operasional'),
          _item(context, Icons.warehouse_outlined, 'Laporan Stok', '/reports/stock'),
          _item(context, Icons.account_balance_wallet_outlined, 'Laporan Kas / Shift', '/reports/cash'),
          const _SectionHeader('Dimensi'),
          _item(context, Icons.person_outline, 'Per Kasir', '/reports/by-cashier'),
          _item(context, Icons.payments_outlined, 'Per Metode Bayar', '/reports/by-payment'),
          _item(context, Icons.category_outlined, 'Per Kategori', '/reports/by-category'),
          _item(context, Icons.schedule, 'Per Jam / Daypart', '/reports/by-hour'),
          ListTile(
            leading: Icon(Icons.handshake_outlined, color: pendingColor),
            title: Text('Piutang Pelanggan', style: TextStyle(color: pendingColor)),
            subtitle: const Text('Segera (M3)'),
            trailing: const Chip(
              label: Text('M3'),
              visualDensity: VisualDensity.compact,
            ),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Fitur ini tersedia di update berikutnya.')),
            ),
          ),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, IconData icon, String label, String route) {
    return ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push(route),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }
}
