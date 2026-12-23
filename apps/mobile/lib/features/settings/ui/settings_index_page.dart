import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class SettingsIndexPage extends StatelessWidget {
  const SettingsIndexPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.storefront),
            title: const Text('Toko'),
            subtitle: const Text('Nama, alamat, logo, timezone'),
            onTap: () => context.push('/settings/store'),
          ),
          ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('Umum'),
            subtitle: const Text('Auto-logout, format tanggal, pembulatan'),
            onTap: () => context.push('/settings/general'),
          ),
          ListTile(
            leading: const Icon(Icons.payments_outlined),
            title: const Text('Pembayaran'),
            onTap: () => context.push('/settings/payment'),
          ),
          ListTile(
            leading: const Icon(Icons.print_outlined),
            title: const Text('Printer'),
            onTap: () => context.push('/settings/printer'),
          ),
          ListTile(
            leading: const Icon(Icons.confirmation_number_outlined),
            title: const Text('Voucher'),
            onTap: () => context.push('/vouchers'),
          ),
          ListTile(
            leading: const Icon(Icons.percent),
            title: const Text('Pajak & Diskon'),
            subtitle: const Text('Tersedia di Sesi 4b'),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Pengaturan pajak & diskon tersedia di Sesi 4b.')),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.backup_outlined),
            title: const Text('Backup'),
            subtitle: const Text('Tersedia di Sesi 5'),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Backup tersedia di Sesi 5.')),
            ),
          ),
        ],
      ),
    );
  }
}
