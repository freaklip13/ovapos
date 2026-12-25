import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
import '../../auth/state/session_notifier.dart';
import '../data/export_service.dart';

/// Generate file lalu share via share_plus dengan progress dialog.
Future<void> runReportExport(
  BuildContext context,
  WidgetRef ref, {
  required String subject,
  String? filterInfo,
  required Future<File> Function(ExportContext ctx) export,
}) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => const Center(child: CircularProgressIndicator()),
  );

  try {
    final settings = await ref.read(settingsRepositoryProvider).getAll();
    final logo = await ref.read(imageServiceProvider).resolveImage(settings[SettingsKeys.storeLogoPath]);
    final user = ref.read(sessionProvider).user;
    final ctx = ExportContext(
      namaToko: settings[SettingsKeys.storeNama] ?? 'OvaPOS',
      alamat: settings[SettingsKeys.storeAlamat] ?? '',
      telepon: settings[SettingsKeys.storeTelepon] ?? '',
      logoPath: logo?.path,
      dicetakOleh: user?.nama ?? '-',
      dicetakAt: DateTime.now(),
      filterInfo: filterInfo,
    );

    final file = await export(ctx);
    if (context.mounted) {
      Navigator.pop(context);
    }
    await Share.shareXFiles([XFile(file.path)], subject: subject);
  } catch (e) {
    if (context.mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export gagal: $e')));
    }
  }
}
