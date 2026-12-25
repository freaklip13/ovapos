import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';

class GeneralSettingsPage extends ConsumerStatefulWidget {
  const GeneralSettingsPage({super.key});

  @override
  ConsumerState<GeneralSettingsPage> createState() => _GeneralSettingsPageState();
}

class _GeneralSettingsPageState extends ConsumerState<GeneralSettingsPage> {
  final _idle = TextEditingController();
  String _dateFormat = 'DD/MM/YYYY';
  String _rounding = 'none';
  bool _allowNegative = false;
  bool _taxIncludeService = true;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _idle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final all = await ref.read(settingsRepositoryProvider).getAll();
    if (!mounted) return;
    setState(() {
      _idle.text = all[SettingsKeys.sessionIdleTimeout] ?? '15';
      _dateFormat = all[SettingsKeys.dateFormat] ?? 'DD/MM/YYYY';
      _rounding = all[SettingsKeys.roundingMode] ?? 'none';
      _allowNegative = all[SettingsKeys.stockAllowNegative] == 'true';
      _taxIncludeService = all[SettingsKeys.taxBaseIncludeService] != 'false';
      _loading = false;
    });
  }

  Future<void> _save() async {
    final idle = int.tryParse(_idle.text.trim()) ?? 15;
    if (idle < 5 || idle > 120) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Auto-logout harus 5–120 menit.')),
      );
      return;
    }
    final settings = ref.read(settingsRepositoryProvider);
    await settings.set(SettingsKeys.sessionIdleTimeout, '$idle');
    await settings.set(SettingsKeys.dateFormat, _dateFormat);
    await settings.set(SettingsKeys.roundingMode, _rounding);
    await settings.set(SettingsKeys.stockAllowNegative, '$_allowNegative');
    await settings.set(SettingsKeys.taxBaseIncludeService, '$_taxIncludeService');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pengaturan umum disimpan.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Umum'),
        actions: [
          IconButton(onPressed: _save, icon: const Icon(CupertinoIcons.check_mark)),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _idle,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Auto-logout idle (menit)',
                    helperText: '5–120 menit, default 15',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _dateFormat,
                  decoration: const InputDecoration(labelText: 'Format tanggal', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'DD/MM/YYYY', child: Text('DD/MM/YYYY')),
                    DropdownMenuItem(value: 'YYYY-MM-DD', child: Text('YYYY-MM-DD')),
                  ],
                  onChanged: (v) => setState(() => _dateFormat = v ?? 'DD/MM/YYYY'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _rounding,
                  decoration: const InputDecoration(labelText: 'Pembulatan total', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'none', child: Text('Tanpa pembulatan')),
                    DropdownMenuItem(value: 'up_100', child: Text('Ke atas (ratusan)')),
                    DropdownMenuItem(value: 'down_100', child: Text('Ke bawah (ratusan)')),
                    DropdownMenuItem(value: 'nearest_100', child: Text('Ratusan terdekat')),
                  ],
                  onChanged: (v) => setState(() => _rounding = v ?? 'none'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Izinkan stok minus'),
                  value: _allowNegative,
                  onChanged: (v) => setState(() => _allowNegative = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Service charge masuk dasar pajak'),
                  value: _taxIncludeService,
                  onChanged: (v) => setState(() => _taxIncludeService = v),
                ),
              ],
            ),
    );
  }
}
