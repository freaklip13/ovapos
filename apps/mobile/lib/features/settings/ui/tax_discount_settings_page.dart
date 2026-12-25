import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
import '../../auth/state/session_notifier.dart';
import '../data/tax_discount_settings_service.dart';

class TaxDiscountSettingsPage extends ConsumerStatefulWidget {
  const TaxDiscountSettingsPage({super.key});

  @override
  ConsumerState<TaxDiscountSettingsPage> createState() => _TaxDiscountSettingsPageState();
}

class _TaxDiscountSettingsPageState extends ConsumerState<TaxDiscountSettingsPage> {
  final _formKey = GlobalKey<FormState>();
  final _taxPersen = TextEditingController();
  final _discountPersen = TextEditingController();
  final _discountNominal = TextEditingController();

  bool _taxEnabled = true;
  String _taxTipe = 'exclusive';
  bool _taxBaseIncludeService = true;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _taxPersen.dispose();
    _discountPersen.dispose();
    _discountNominal.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final all = await ref.read(settingsRepositoryProvider).getAll();
    if (!mounted) return;
    setState(() {
      _taxEnabled = all[SettingsKeys.taxEnabled] != 'false';
      _taxPersen.text = percentFromBasisPoint(
        int.tryParse(all[SettingsKeys.taxPersen] ?? '') ?? 1100,
      );
      _taxTipe = all[SettingsKeys.taxTipe] == 'inclusive' ? 'inclusive' : 'exclusive';
      _taxBaseIncludeService = all[SettingsKeys.taxBaseIncludeService] != 'false';
      _discountPersen.text = percentFromBasisPoint(
        int.tryParse(all[SettingsKeys.discountLimitPersen] ?? '') ?? 0,
      );
      _discountNominal.text = all[SettingsKeys.discountLimitNominal] ?? '0';
      _loading = false;
    });
  }

  String? _validatePercent(String? value) {
    final bp = parsePercentToBasisPoint(value ?? '');
    if (bp == null) {
      return 'Masukkan angka 0–100.';
    }
    if (bp < 0 || bp > 10000) {
      return 'Persen harus 0–100%.';
    }
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final taxPersenBp = parsePercentToBasisPoint(_taxPersen.text);
    final discountPersenBp = parsePercentToBasisPoint(_discountPersen.text);
    final discountNominal = int.tryParse(_discountNominal.text.trim());
    if (taxPersenBp == null || discountPersenBp == null || discountNominal == null) {
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(taxDiscountSettingsServiceProvider).save(
            taxEnabled: _taxEnabled,
            taxPersenBp: taxPersenBp,
            taxTipe: _taxTipe,
            taxBaseIncludeService: _taxBaseIncludeService,
            discountLimitPersenBp: discountPersenBp,
            discountLimitNominal: discountNominal,
            userId: ref.read(sessionProvider).user?.id,
          );
      ref.invalidate(calculationConfigProvider);
      ref.invalidate(appSettingsProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengaturan pajak & diskon disimpan.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan pengaturan: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pajak & Diskon'),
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
                  Text('Pajak', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Pajak aktif'),
                    value: _taxEnabled,
                    onChanged: (value) => setState(() => _taxEnabled = value),
                  ),
                  TextFormField(
                    controller: _taxPersen,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: const InputDecoration(
                      labelText: 'Persen PPN',
                      suffixText: '%',
                      helperText: 'Contoh: 11 untuk PPN 11%. Maksimal 100%.',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validatePercent,
                  ),
                  const SizedBox(height: 8),
                  Text('Tipe pajak', style: Theme.of(context).textTheme.labelLarge),
                  RadioListTile<String>(
                    value: 'exclusive',
                    groupValue: _taxTipe,
                    onChanged: (value) => setState(() => _taxTipe = value ?? 'exclusive'),
                    title: const Text('Exclusive'),
                    subtitle: const Text('Pajak ditambahkan ke total belanja.'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  RadioListTile<String>(
                    value: 'inclusive',
                    groupValue: _taxTipe,
                    onChanged: (value) => setState(() => _taxTipe = value ?? 'inclusive'),
                    title: const Text('Inclusive'),
                    subtitle: const Text('Pajak sudah termasuk dalam harga jual.'),
                    contentPadding: EdgeInsets.zero,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tax base include service'),
                    subtitle: const Text('Service charge masuk ke dasar pengenaan pajak.'),
                    value: _taxBaseIncludeService,
                    onChanged: (value) => setState(() => _taxBaseIncludeService = value),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(CupertinoIcons.info_circle, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text('Pajak akan ditampilkan di struk jika aktif.'),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 32),
                  Text('Diskon', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _discountPersen,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                    decoration: const InputDecoration(
                      labelText: 'Limit diskon kasir — persen',
                      suffixText: '%',
                      helperText: '0 berarti semua diskon kasir butuh approval manager.',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validatePercent,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _discountNominal,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Limit diskon kasir — nominal',
                      prefixText: 'Rp ',
                      helperText: '0 berarti semua diskon kasir butuh approval manager.',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      final n = int.tryParse(value?.trim() ?? '');
                      if (n == null || n < 0) {
                        return 'Nominal harus angka >= 0.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(CupertinoIcons.info_circle, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Kasir hanya bisa beri diskon sampai batas ini. '
                            'Di atas batas, butuh approval PIN manager.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
