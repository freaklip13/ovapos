import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ReportIndexPage extends StatelessWidget {
  const ReportIndexPage({super.key});

  @override
  Widget build(BuildContext context) {
    void comingSoon() {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tersedia di update berikutnya.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Laporan')),
      body: ListView(
        children: [
          const _SectionHeader('Ringkasan'),
          ListTile(
            leading: const Icon(Icons.dashboard_outlined),
            title: const Text('Dashboard'),
            onTap: () => context.push('/dashboard'),
          ),
          const _SectionHeader('Penjualan'),
          ListTile(
            leading: const Icon(Icons.receipt_long_outlined),
            title: const Text('Laporan Penjualan'),
            onTap: () => context.push('/reports/sales'),
          ),
          ListTile(
            leading: const Icon(Icons.trending_up),
            title: const Text('Laporan Laba'),
            subtitle: const Text('Sesi 4b-ii'),
            onTap: comingSoon,
          ),
          ListTile(
            leading: const Icon(Icons.inventory_2_outlined),
            title: const Text('Laporan Produk'),
            subtitle: const Text('Sesi 4b-ii'),
            onTap: comingSoon,
          ),
          const _SectionHeader('Operasional'),
          ListTile(
            leading: const Icon(Icons.warehouse_outlined),
            title: const Text('Laporan Stok'),
            subtitle: const Text('Sesi 4b-ii'),
            onTap: comingSoon,
          ),
          ListTile(
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: const Text('Laporan Kas / Shift'),
            subtitle: const Text('Sesi 4b-ii'),
            onTap: comingSoon,
          ),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Laporan per Kasir'),
            subtitle: const Text('Sesi 4b-ii'),
            onTap: comingSoon,
          ),
          ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Laporan per Metode'),
            subtitle: const Text('Sesi 4b-ii'),
            onTap: comingSoon,
          ),
          ListTile(
            leading: const Icon(Icons.category_outlined),
            title: const Text('Laporan per Kategori'),
            subtitle: const Text('Sesi 4b-ii'),
            onTap: comingSoon,
          ),
        ],
      ),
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
