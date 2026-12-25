import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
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
          _item(context, CupertinoIcons.square_grid_2x2, 'Dashboard', '/dashboard'),
          const _SectionHeader('Penjualan'),
          _item(context, CupertinoIcons.doc_text, 'Laporan Penjualan', '/reports/sales'),
          _item(context, CupertinoIcons.graph_square, 'Laporan Laba', '/reports/profit'),
          _item(context, CupertinoIcons.cube_box, 'Laporan Produk', '/reports/products'),
          _item(context, CupertinoIcons.doc_text, 'Laporan Pajak', '/reports/tax'),
          const _SectionHeader('Operasional'),
          _item(context, CupertinoIcons.cube_box, 'Laporan Stok', '/reports/stock'),
          _item(context, CupertinoIcons.money_dollar_circle, 'Laporan Kas / Shift', '/reports/cash'),
          const _SectionHeader('Dimensi'),
          _item(context, CupertinoIcons.person, 'Per Kasir', '/reports/by-cashier'),
          _item(context, CupertinoIcons.money_dollar, 'Per Metode Bayar', '/reports/by-payment'),
          _item(context, CupertinoIcons.square_grid_2x2, 'Per Kategori', '/reports/by-category'),
          _item(context, CupertinoIcons.clock, 'Per Jam / Daypart', '/reports/by-hour'),
          ListTile(
            // Cupertino tidak punya ikon handshake; person_2 terdekat.
            leading: Icon(CupertinoIcons.person_2, color: pendingColor),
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
      trailing: const Icon(CupertinoIcons.chevron_right),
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
