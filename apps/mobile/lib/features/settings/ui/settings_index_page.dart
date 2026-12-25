import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:go_router/go_router.dart';

class SettingsIndexPage extends StatelessWidget {
  const SettingsIndexPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          ListTile(
            // Tidak ada ikon storefront di Cupertino; house terdekat.
            leading: const Icon(CupertinoIcons.house),
            title: const Text('Toko'),
            subtitle: const Text('Nama, alamat, logo, timezone'),
            onTap: () => context.push('/settings/store'),
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.slider_horizontal_3),
            title: const Text('Umum'),
            subtitle: const Text('Auto-logout, format tanggal, pembulatan'),
            onTap: () => context.push('/settings/general'),
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.money_dollar),
            title: const Text('Pembayaran'),
            onTap: () => context.push('/settings/payment'),
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.printer),
            title: const Text('Printer'),
            onTap: () => context.push('/settings/printer'),
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.ticket),
            title: const Text('Voucher'),
            onTap: () => context.push('/vouchers'),
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.arrow_up_doc),
            title: const Text('Backup & Restore'),
            onTap: () => context.push('/settings/backup'),
          ),
          ListTile(
            leading: const Icon(CupertinoIcons.percent),
            title: const Text('Pajak & Diskon'),
            subtitle: const Text('PPN, tipe pajak, limit diskon kasir'),
            onTap: () => context.push('/settings/tax_discount'),
          ),
        ],
      ),
    );
  }
}
