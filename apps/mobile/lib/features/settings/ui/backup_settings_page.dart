import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../auth/state/session_notifier.dart';
import '../../sales/state/cart_notifier.dart';
import '../../backup/data/restore_service.dart';
import '../../backup/ui/restore_confirm_dialog.dart';

class BackupSettingsPage extends ConsumerStatefulWidget {
  const BackupSettingsPage({super.key});

  @override
  ConsumerState<BackupSettingsPage> createState() => _BackupSettingsPageState();
}

class _BackupSettingsPageState extends ConsumerState<BackupSettingsPage> {
  List<Backup> _backups = const [];
  bool _autoEnabled = true;
  bool _busy = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final backups = await ref.read(backupServiceProvider).listBackups();
    final auto = await ref.read(settingsRepositoryProvider).get('backup.auto_enabled');
    if (!mounted) return;
    setState(() {
      _backups = backups;
      _autoEnabled = auto != 'false';
      _loading = false;
    });
  }

  Future<void> _backupNow() async {
    setState(() => _busy = true);
    final result = await ref.read(backupServiceProvider).manualBackup();
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success ? 'Backup berhasil.' : 'Backup gagal: ${result.errorMessage ?? '-'}',
        ),
      ),
    );
    await _load();
  }

  Future<void> _delete(Backup backup) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus backup?'),
        content: const Text('File backup akan dihapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(backupServiceProvider).deleteBackup(backup.id);
      await _load();
    }
  }

  Future<void> _share(Backup backup) async {
    final file = await ref.read(backupServiceProvider).resolveBackupFile(backup);
    if (file == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('File backup tidak ditemukan.')));
      }
      return;
    }
    await Share.shareXFiles([XFile(file.path)], subject: 'Backup OvaPOS');
  }

  Future<void> _restoreBackup(Backup backup) async {
    try {
      final preview = await ref.read(restoreServiceProvider).preview(backup.id);
      if (!mounted) return;
      await showRestoreDialog(
        context: context,
        ref: ref,
        preview: preview,
        restore: (approverUserId) => ref.read(restoreServiceProvider).restore(
              backup.id,
              approverUserId: approverUserId,
              cartIsEmpty: ref.read(cartProvider).isEmpty,
            ),
      );
    } on RestoreException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _restoreFromFile() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.any);
    final path = picked?.files.single.path;
    if (path == null || !mounted) return;

    try {
      final file = File(path);
      final preview = await ref.read(restoreServiceProvider).previewFromFile(file);
      if (!mounted) return;
      await showRestoreDialog(
        context: context,
        ref: ref,
        preview: preview,
        restore: (approverUserId) => ref.read(restoreServiceProvider).restoreFromFile(
              file,
              approverUserId: approverUserId,
              cartIsEmpty: ref.read(cartProvider).isEmpty,
            ),
      );
    } on RestoreException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _exportData() async {
    setState(() => _busy = true);
    try {
      final file = await ref.read(exportDataServiceProvider).exportAllData();
      await Share.shareXFiles([XFile(file.path)], subject: 'Export Data OvaPOS');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _size(int bytes) {
    if (bytes >= 1024 * 1024) return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '$bytes B';
  }

  String _dateTime(String iso) {
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return iso;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final permissions = ref.watch(sessionProvider.select((s) => s.permissions));
    final canRestore = permissions.contains('backup.restore');
    final canCreate = permissions.contains('backup.create') || canRestore;

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Backup otomatis'),
                    subtitle: const Text('Berjalan saat aplikasi dibuka di hari baru'),
                    value: _autoEnabled,
                    onChanged: (value) async {
                      setState(() => _autoEnabled = value);
                      await ref.read(settingsRepositoryProvider).set('backup.auto_enabled', '$value');
                    },
                  ),
                  SizedBox(
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: (_busy || !canCreate) ? null : _backupNow,
                      icon: _busy
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(CupertinoIcons.arrow_up_doc),
                      label: const Text('Backup Sekarang'),
                    ),
                  ),
                  const Divider(height: 24),
                  Text('Daftar Backup', style: Theme.of(context).textTheme.titleMedium),
                  if (_backups.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Belum ada backup.'),
                    ),
                  for (final backup in _backups)
                    Card(
                      child: ListTile(
                        title: Text(_dateTime(backup.createdAt)),
                        subtitle: Text(
                          '${backup.jenis == 'drive' ? 'DRIVE' : 'MANUAL'} · ${_size(backup.ukuranBytes)} · '
                          '${backup.status} · v${backup.schemaVersion}',
                        ),
                        leading: Icon(
                          backup.status == 'sukses' ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.exclamationmark_circle,
                          color: backup.status == 'sukses' ? Colors.green : Colors.red,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (backup.status == 'sukses' && canRestore)
                              IconButton(
                                tooltip: 'Restore',
                                icon: const Icon(CupertinoIcons.arrow_counterclockwise),
                                onPressed: () => _restoreBackup(backup),
                              ),
                            IconButton(
                              tooltip: 'Share',
                              icon: const Icon(CupertinoIcons.share),
                              onPressed: () => _share(backup),
                            ),
                            IconButton(
                              tooltip: 'Hapus',
                              icon: const Icon(CupertinoIcons.delete),
                              onPressed: () => _delete(backup),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const Divider(height: 24),
                  Text('Restore dari File', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: canRestore ? _restoreFromFile : null,
                    icon: const Icon(CupertinoIcons.folder_open),
                    label: const Text('Pilih File Backup (.db)'),
                  ),
                  const Divider(height: 24),
                  Text('Export Data', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _exportData,
                    icon: const Icon(CupertinoIcons.arrow_down_circle),
                    label: const Text('Export Semua Data (XLSX)'),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Export bukan backup dan tidak dapat di-restore.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
    );
  }
}
