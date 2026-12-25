import 'dart:io';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
import '../../printing/data/escpos_service.dart';
import '../../printing/data/printer_transport.dart';

class PrinterSettingsPage extends ConsumerStatefulWidget {
  const PrinterSettingsPage({super.key});

  @override
  ConsumerState<PrinterSettingsPage> createState() => _PrinterSettingsPageState();
}

class _PrinterSettingsPageState extends ConsumerState<PrinterSettingsPage> {
  final _header = TextEditingController();
  final _footer = TextEditingController();
  Map<String, String> _settings = const {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _header.dispose();
    _footer.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final all = await ref.read(settingsRepositoryProvider).getAll();
    if (!mounted) return;
    setState(() {
      _settings = all;
      _header.text = all[SettingsKeys.receiptHeaderText] ?? '';
      _footer.text = all[SettingsKeys.receiptFooterText] ?? '';
      _loading = false;
    });
  }

  String _get(String key, [String fallback = '']) => _settings[key] ?? fallback;

  bool _flag(String key, {bool fallback = true}) =>
      _settings.containsKey(key) ? _settings[key] == 'true' : fallback;

  Future<void> _save(String key, String value) async {
    await ref.read(settingsRepositoryProvider).set(key, value);
    if (mounted) {
      setState(() => _settings = {..._settings, key: value});
    }
  }

  Future<bool> _ensurePermissions() async {
    if (!Platform.isAndroid) {
      return true;
    }
    final results = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    final scan = results[Permission.bluetoothScan]?.isGranted ?? false;
    final connect = results[Permission.bluetoothConnect]?.isGranted ?? false;
    if (!scan || !connect) {
      if (mounted) {
        final open = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Izin Bluetooth diperlukan'),
            content: const Text('Izinkan Bluetooth untuk memindai dan menghubungkan printer.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Buka Pengaturan')),
            ],
          ),
        );
        if (open == true) {
          await openAppSettings();
        }
      }
      return false;
    }
    return true;
  }

  Future<void> _scan({required bool kitchen}) async {
    final allowed = await _ensurePermissions();
    if (!mounted) {
      return;
    }
    if (!allowed) {
      return;
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    List<PrinterDevice> devices = const [];
    String? error;
    try {
      devices = await ref.read(printerConnectionProvider).scan();
    } catch (e) {
      error = e.toString();
    }

    if (!mounted) return;
    Navigator.pop(context);

    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Scan gagal: $error')));
      return;
    }
    if (devices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak ada printer ditemukan.')));
      return;
    }

    final picked = await showModalBottomSheet<PrinterDevice>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(title: Text('Pilih Printer')),
            for (final device in devices)
              ListTile(
                leading: const Icon(CupertinoIcons.printer),
                title: Text(device.name),
                subtitle: Text('${device.id} · RSSI ${device.rssi}'),
                onTap: () => Navigator.pop(context, device),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;

    try {
      await ref.read(printerConnectionProvider).connect(picked.id);
      await _save(kitchen ? SettingsKeys.printerKitchenId : SettingsKeys.printerActiveId, picked.id);
      await _save(kitchen ? SettingsKeys.printerKitchenName : SettingsKeys.printerActiveName, picked.name);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Terhubung: ${picked.name}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal terhubung: $e')));
      }
    }
  }

  Future<void> _testPrint() async {
    final printer = ref.read(printerConnectionProvider);
    if (!printer.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Printer belum terhubung.')));
      return;
    }
    final paper = _get(SettingsKeys.printerPaperWidth, '58') == '80' ? PaperSize.mm80 : PaperSize.mm58;
    try {
      final bytes = await const EscPosService().generateTest(paper: paper);
      await printer.write(bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Test print terkirim.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Test print gagal: $e')));
      }
    }
  }

  Future<void> _disconnect() async {
    await ref.read(printerConnectionProvider).disconnect();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final printer = ref.read(printerConnectionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Printer'),
        actions: [
          IconButton(
            tooltip: 'Simpan teks struk',
            icon: const Icon(CupertinoIcons.check_mark),
            onPressed: () async {
              await _save(SettingsKeys.receiptHeaderText, _header.text.trim());
              await _save(SettingsKeys.receiptFooterText, _footer.text.trim());
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teks struk disimpan.')));
              }
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                _printerCard(
                  title: 'Printer Pelanggan',
                  nameKey: SettingsKeys.printerActiveName,
                  idKey: SettingsKeys.printerActiveId,
                  kitchen: false,
                  printer: printer,
                ),
                _printerCard(
                  title: 'Printer Dapur (opsional)',
                  nameKey: SettingsKeys.printerKitchenName,
                  idKey: SettingsKeys.printerKitchenId,
                  kitchen: true,
                  printer: printer,
                ),
                const Divider(height: 24),
                const Text('Lebar Kertas', style: TextStyle(fontWeight: FontWeight.bold)),
                RadioListTile<int>(
                  value: 58,
                  groupValue: int.tryParse(_get(SettingsKeys.printerPaperWidth, '58')) ?? 58,
                  title: const Text('58 mm (32 karakter)'),
                  onChanged: (value) => _save(SettingsKeys.printerPaperWidth, '$value'),
                ),
                RadioListTile<int>(
                  value: 80,
                  groupValue: int.tryParse(_get(SettingsKeys.printerPaperWidth, '58')) ?? 58,
                  title: const Text('80 mm (48 karakter)'),
                  onChanged: (value) => _save(SettingsKeys.printerPaperWidth, '$value'),
                ),
                const Divider(height: 24),
                const Text('Konten Struk', style: TextStyle(fontWeight: FontWeight.bold)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan logo'),
                  value: _flag(SettingsKeys.receiptShowLogo),
                  onChanged: (v) => _save(SettingsKeys.receiptShowLogo, '$v'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan nama pelanggan'),
                  value: _flag(SettingsKeys.receiptShowCustomer, fallback: false),
                  onChanged: (v) => _save(SettingsKeys.receiptShowCustomer, '$v'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan QR'),
                  value: _flag(SettingsKeys.receiptShowQr),
                  onChanged: (v) => _save(SettingsKeys.receiptShowQr, '$v'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Tampilkan NPWP'),
                  value: _flag(SettingsKeys.receiptShowNpwp, fallback: false),
                  onChanged: (v) => _save(SettingsKeys.receiptShowNpwp, '$v'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _header,
                  maxLines: 2,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Header struk', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _footer,
                  maxLines: 3,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Footer struk', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 8),
                const Text('Mode QR'),
                RadioListTile<String>(
                  value: 'qris_statis',
                  groupValue: _get(SettingsKeys.receiptQrMode, 'qris_statis'),
                  title: const Text('QRIS statis'),
                  onChanged: (value) => _save(SettingsKeys.receiptQrMode, value!),
                ),
                const RadioListTile<String>(
                  value: 'link_verifikasi',
                  groupValue: 'qris_statis',
                  title: Text('Link verifikasi (M3)'),
                  onChanged: null,
                ),
                const Divider(height: 24),
                const Text('Auto-print & Drawer', style: TextStyle(fontWeight: FontWeight.bold)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto-print struk'),
                  value: _flag(SettingsKeys.printerAutoPrintStruk),
                  onChanged: (v) => _save(SettingsKeys.printerAutoPrintStruk, '$v'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto-print kitchen ticket'),
                  value: _flag(SettingsKeys.printerAutoPrintKitchen),
                  onChanged: (v) => _save(SettingsKeys.printerAutoPrintKitchen, '$v'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Buka cash drawer otomatis (tunai)'),
                  value: _flag(SettingsKeys.paymentCashDrawerAuto),
                  onChanged: (v) => _save(SettingsKeys.paymentCashDrawerAuto, '$v'),
                ),
              ],
            ),
    );
  }

  Widget _printerCard({
    required String title,
    required String nameKey,
    required String idKey,
    required bool kitchen,
    required PrinterConnection printer,
  }) {
    final name = _get(nameKey);
    final connected = printer.isConnected;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(name.isEmpty ? 'Belum ada printer' : name),
            Text(
              connected ? 'Terhubung' : 'Terputus',
              style: TextStyle(color: connected ? Colors.green : Colors.red),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _scan(kitchen: kitchen),
                  icon: const Icon(CupertinoIcons.bluetooth),
                  label: Text(name.isEmpty ? 'Scan Printer' : 'Ganti'),
                ),
                if (!kitchen)
                  OutlinedButton.icon(
                    onPressed: _testPrint,
                    icon: const Icon(CupertinoIcons.printer),
                    label: const Text('Test Print'),
                  ),
                if (connected)
                  TextButton(
                    onPressed: _disconnect,
                    child: const Text('Disconnect'),
                  ),
                if (kitchen && idKey.isNotEmpty && name.isNotEmpty)
                  TextButton(
                    onPressed: () async {
                      await _save(idKey, '');
                      await _save(nameKey, '');
                    },
                    child: const Text('Hapus'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
