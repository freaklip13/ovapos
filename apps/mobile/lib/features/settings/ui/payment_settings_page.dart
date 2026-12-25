import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';

class PaymentSettingsPage extends ConsumerStatefulWidget {
  const PaymentSettingsPage({super.key});

  @override
  ConsumerState<PaymentSettingsPage> createState() => _PaymentSettingsPageState();
}

class _PaymentSettingsPageState extends ConsumerState<PaymentSettingsPage> {
  final _merchant = TextEditingController();
  final _bankNama = TextEditingController();
  final _bankNomor = TextEditingController();
  final _bankPemilik = TextEditingController();

  bool _qrisEnabled = true;
  bool _transferEnabled = true;
  bool _kartuEnabled = false;
  String? _qrisPath;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_merchant, _bankNama, _bankNomor, _bankPemilik]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final all = await ref.read(settingsRepositoryProvider).getAll();
    if (!mounted) return;
    setState(() {
      _merchant.text = all[SettingsKeys.qrisMerchantName] ?? '';
      _bankNama.text = all[SettingsKeys.paymentBankNama] ?? '';
      _bankNomor.text = all[SettingsKeys.paymentBankNomor] ?? '';
      _bankPemilik.text = all[SettingsKeys.paymentBankPemilik] ?? '';
      _qrisEnabled = all[SettingsKeys.paymentQrisEnabled] != 'false';
      _transferEnabled = all[SettingsKeys.paymentTransferEnabled] != 'false';
      _kartuEnabled = all[SettingsKeys.paymentKartuEnabled] == 'true';
      _qrisPath = all[SettingsKeys.paymentQrisStaticImage];
      _loading = false;
    });
  }

  Future<void> _pickQris() async {
    final picked = await ref.read(imageServiceProvider).pickAndCompress(source: ImageSource.gallery);
    if (picked == null) return;
    final path = await ref.read(imageServiceProvider).savePaymentQrisImage(picked);
    if (mounted) setState(() => _qrisPath = path);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final settings = ref.read(settingsRepositoryProvider);
    await settings.set(SettingsKeys.qrisMerchantName, _merchant.text.trim());
    await settings.set(SettingsKeys.paymentBankNama, _bankNama.text.trim());
    await settings.set(SettingsKeys.paymentBankNomor, _bankNomor.text.trim());
    await settings.set(SettingsKeys.paymentBankPemilik, _bankPemilik.text.trim());
    await settings.set(SettingsKeys.paymentQrisEnabled, _qrisEnabled.toString());
    await settings.set(SettingsKeys.paymentTransferEnabled, _transferEnabled.toString());
    await settings.set(SettingsKeys.paymentKartuEnabled, _kartuEnabled.toString());
    if (_qrisPath != null) {
      await settings.set(SettingsKeys.paymentQrisStaticImage, _qrisPath!);
    }
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengaturan pembayaran disimpan.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan Pembayaran')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('QRIS'),
                  value: _qrisEnabled,
                  onChanged: (v) => setState(() => _qrisEnabled = v),
                ),
                Row(
                  children: [
                    Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(border: Border.all(color: Colors.grey)),
                      child: _qrisPath == null
                          ? const Icon(CupertinoIcons.qrcode)
                          : FutureBuilder<File?>(
                              future: ref.read(imageServiceProvider).resolveImage(_qrisPath),
                              builder: (context, snapshot) {
                                final file = snapshot.data;
                                if (file == null) return const Icon(CupertinoIcons.qrcode);
                                return Image.file(file, fit: BoxFit.contain);
                              },
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickQris,
                        icon: const Icon(CupertinoIcons.arrow_up_doc),
                        label: const Text('Upload QRIS'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _merchant,
                  decoration: const InputDecoration(labelText: 'Nama merchant QRIS', border: OutlineInputBorder()),
                ),
                const Divider(height: 32),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Transfer Bank'),
                  value: _transferEnabled,
                  onChanged: (v) => setState(() => _transferEnabled = v),
                ),
                TextField(
                  controller: _bankNama,
                  decoration: const InputDecoration(labelText: 'Nama bank', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bankNomor,
                  decoration: const InputDecoration(labelText: 'Nomor rekening', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _bankPemilik,
                  decoration: const InputDecoration(labelText: 'Nama pemilik rekening', border: OutlineInputBorder()),
                ),
                const Divider(height: 32),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kartu Debit/Kredit'),
                  value: _kartuEnabled,
                  onChanged: (v) => setState(() => _kartuEnabled = v),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Simpan'),
                  ),
                ),
              ],
            ),
    );
  }
}
