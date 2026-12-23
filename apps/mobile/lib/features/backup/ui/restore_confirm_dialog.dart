import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/auth/approval_dialog.dart';
import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../auth/state/session_notifier.dart';
import '../data/restore_service.dart';

/// Dialog restore 3 lapis: preview → ketik RESTORE → PIN owner.
Future<bool> showRestoreDialog({
  required BuildContext context,
  required WidgetRef ref,
  required RestorePreview preview,
  required Future<AppDatabase> Function(String approverUserId) restore,
}) async {
  final currentSchema = ref.read(databaseProvider).schemaVersion;

  final proceed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Restore Backup'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _info('Tanggal backup', preview.backupCreatedAt?.toString() ?? preview.backup?.createdAt ?? '-'),
            _info('Jenis', preview.backup?.jenis ?? 'file'),
            _info('Ukuran', preview.backup == null ? '-' : '${preview.backup!.ukuranBytes} bytes'),
            _info(
              'Schema',
              preview.schemaVersion == currentSchema
                  ? 'v${preview.schemaVersion}'
                  : 'v${preview.schemaVersion} → v$currentSchema',
            ),
            const Divider(height: 20),
            _info('Transaksi', '${preview.transactionCount}'),
            _info('Produk', '${preview.productCount}'),
            _info('Pelanggan', '${preview.customerCount}'),
            _info('Staff', '${preview.staffCount}'),
            const SizedBox(height: 12),
            if (preview.blocker != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                color: Colors.red.shade100,
                child: Text(preview.blocker!, style: const TextStyle(color: Colors.red)),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                color: Colors.amber.shade100,
                child: const Text(
                  'Data saat ini akan diganti. Backup keselamatan dibuat otomatis sebelum restore.',
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Tutup')),
        if (preview.blocker == null)
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lanjutkan')),
      ],
    ),
  );
  if (proceed != true) return false;
  if (!context.mounted) return false;

  final typed = await showDialog<bool>(
    context: context,
    builder: (context) {
      final controller = TextEditingController();
      return StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Konfirmasi Restore'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Ketik RESTORE (huruf kapital) untuk konfirmasi.'),
              const SizedBox(height: 8),
              TextField(
                controller: controller,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(
              onPressed: controller.text == 'RESTORE' ? () => Navigator.pop(context, true) : null,
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      );
    },
  );
  if (typed != true) return false;
  if (!context.mounted) return false;

  final approver = await requestManagerApproval(context, ref, action: 'Restore backup');
  if (approver == null) return false;

  if (!context.mounted) return false;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const AlertDialog(
      content: Row(
        children: [
          CircularProgressIndicator(),
          SizedBox(width: 16),
          Expanded(child: Text('Memproses restore... jangan tutup aplikasi.')),
        ],
      ),
    ),
  );

  try {
    final newDb = await restore(approver.id);
    if (context.mounted) Navigator.pop(context);

    ref.read(databaseProvider.notifier).replace(newDb);
    ref.invalidate(sessionProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Restore berhasil. Silakan login ulang.')),
      );
      context.go('/login');
    }
    return true;
  } on RestoreException catch (e) {
    if (e.recoveredDb != null) {
      ref.read(databaseProvider.notifier).replace(e.recoveredDb!);
    }
    if (context.mounted) {
      Navigator.pop(context);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restore gagal'),
          content: Text('${e.message}\n\nData lama dipulihkan.'),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
          ],
        ),
      );
    }
    return false;
  } catch (e) {
    if (context.mounted) {
      Navigator.pop(context);
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restore gagal'),
          content: Text('$e'),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
          ],
        ),
      );
    }
    return false;
  }
}

Widget _info(String label, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.grey))),
        Expanded(child: Text(value)),
      ],
    ),
  );
}
