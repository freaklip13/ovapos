import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';

class StoreSettingsPage extends ConsumerStatefulWidget {
  const StoreSettingsPage({super.key});

  @override
  ConsumerState<StoreSettingsPage> createState() => _StoreSettingsPageState();
}

class _StoreSettingsPageState extends ConsumerState<StoreSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _alamat = TextEditingController();
  final _telepon = TextEditingController();
  final _email = TextEditingController();
  final _npwp = TextEditingController();

  String _timezone = 'Asia/Jakarta';
  String? _logoPath;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await ref.read(settingsRepositoryProvider).getAll();
    if (!mounted) return;
    setState(() {
      _nama.text = all[SettingsKeys.storeNama] ?? '';
      _alamat.text = all[SettingsKeys.storeAlamat] ?? '';
      _telepon.text = all[SettingsKeys.storeTelepon] ?? '';
      _email.text = all[SettingsKeys.storeEmail] ?? '';
      _npwp.text = all[SettingsKeys.storeNpwp] ?? '';
      _timezone = all[SettingsKeys.storeTimezone] ?? 'Asia/Jakarta';
      _logoPath = all[SettingsKeys.storeLogoPath];
      _loading = false;
    });
  }

  @override
  void dispose() {
    for (final c in [_nama, _alamat, _telepon, _email, _npwp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final picked = await ref
        .read(imageServiceProvider)
        .pickAndCompress(source: ImageSource.gallery, maxSize: 512);
    if (picked == null) return;
    final path = await ref.read(imageServiceProvider).saveImage('store/logo.jpg', picked);
    if (mounted) setState(() => _logoPath = path);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final settings = ref.read(settingsRepositoryProvider);
    await settings.set(SettingsKeys.storeNama, _nama.text.trim());
    await settings.set(SettingsKeys.storeAlamat, _alamat.text.trim());
    await settings.set(SettingsKeys.storeTelepon, _telepon.text.trim());
    await settings.set(SettingsKeys.storeEmail, _email.text.trim());
    await settings.set(SettingsKeys.storeNpwp, _npwp.text.trim());
    await settings.set(SettingsKeys.storeTimezone, _timezone);
    if (_logoPath != null) {
      await settings.set(SettingsKeys.storeLogoPath, _logoPath!);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengaturan toko disimpan.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Toko'),
        actions: [
          IconButton(
            tooltip: 'Simpan',
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(CupertinoIcons.check_mark),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: InkWell(
                      onTap: _pickLogo,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          border: Border.all(color: Theme.of(context).colorScheme.outline),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _logoPath == null
                            // Tidak ada ikon storefront di Cupertino; house terdekat.
                            ? const Icon(CupertinoIcons.house, size: 48)
                            : FutureBuilder<File?>(
                                future: ref.read(imageServiceProvider).resolveImage(_logoPath),
                                builder: (context, snapshot) {
                                  final file = snapshot.data;
                                  if (file == null) return const Icon(CupertinoIcons.house, size: 48);
                                  return Image.file(file, fit: BoxFit.cover);
                                },
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nama,
                    maxLength: 100,
                    decoration: const InputDecoration(labelText: 'Nama toko', border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama toko wajib diisi.' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _alamat,
                    maxLines: 3,
                    maxLength: 300,
                    decoration: const InputDecoration(labelText: 'Alamat', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _telepon,
                    decoration: const InputDecoration(labelText: 'Telepon', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return null;
                      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
                          ? null
                          : 'Format email tidak valid.';
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _npwp,
                    decoration: const InputDecoration(labelText: 'NPWP (opsional)', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _timezone,
                    decoration: const InputDecoration(labelText: 'Timezone', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'Asia/Jakarta', child: Text('WIB (Asia/Jakarta)')),
                      DropdownMenuItem(value: 'Asia/Makassar', child: Text('WITA (Asia/Makassar)')),
                      DropdownMenuItem(value: 'Asia/Jayapura', child: Text('WIT (Asia/Jayapura)')),
                    ],
                    onChanged: (value) => setState(() => _timezone = value ?? 'Asia/Jakarta'),
                  ),
                ],
              ),
            ),
    );
  }
}
