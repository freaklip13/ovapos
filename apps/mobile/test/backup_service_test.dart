import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/backup/data/backup_service.dart';
import 'package:ovapos/features/settings/data/settings_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late Directory documents;
  late DateTime currentNow;
  late BackupService service;

  setUp(() async {
    db = createInMemoryDb();
    documents = await Directory.systemTemp.createTemp('ovapos_backup_');
    currentNow = DateTime(2026, 12, 23, 10);
    service = BackupService(
      db,
      SettingsRepository(db),
      documentsDirectory: () async => documents,
      now: () => currentNow,
    );
  });

  tearDown(() async {
    await db.close();
    if (await documents.exists()) {
      await documents.delete(recursive: true);
    }
  });

  test('autoBackup pertama membuat file dan baris backups', () async {
    final result = await service.autoBackup();
    expect(result.success, isTrue);
    expect(result.backup?.status, 'sukses');
    expect(result.backup?.jenis, 'lokal');
    expect(result.backup?.path, startsWith('backups/ovapos-auto-'));
    expect(await service.resolveBackupFile(result.backup!), isNotNull);
  });

  test('autoBackup kedua di hari yang sama di-skip', () async {
    await service.autoBackup();
    final second = await service.autoBackup();
    expect(second.skipped, isTrue);
    expect((await service.listBackups()).length, 1);
  });

  test('manualBackup selalu membuat file', () async {
    await service.autoBackup();
    final manual = await service.manualBackup();
    expect(manual.success, isTrue);
    expect(manual.backup?.path, startsWith('backups/ovapos-backup-'));
    expect((await service.listBackups()).length, 2);
  });

  test('retensi auto menyisakan 7 file terbaru', () async {
    for (var i = 0; i < 8; i++) {
      currentNow = DateTime(2026, 12, 1 + i, 10);
      final result = await service.autoBackup();
      expect(result.success, isTrue);
    }

    final rows = await service.listBackups();
    expect(rows.length, 7);
    final files = Directory('${documents.path}/backups').listSync().whereType<File>().toList();
    expect(files.length, 7);
    final newest = rows.first.path;
    expect(files.any((f) => f.path.replaceAll('\\', '/').endsWith(newest)), isTrue);
  });

  test('computeChecksum SHA-256 hex 64 karakter', () async {
    final file = File('${documents.path}/x.txt');
    await file.writeAsString('hello');
    expect((await service.computeChecksum(file)).length, 64);
  });

  test('deleteBackup menghapus file dan metadata', () async {
    final result = await service.autoBackup();
    final file = await service.resolveBackupFile(result.backup!);
    await service.deleteBackup(result.backup!.id);

    expect(await file!.exists(), isFalse);
    expect(await (db.select(db.backups)..where((t) => t.id.equals(result.backup!.id))).getSingleOrNull(), isNull);
  });

  test('nama file auto dan manual sesuai format', () async {
    final auto = await service.autoBackup();
    final manual = await service.manualBackup();
    expect(auto.backup!.path, matches(RegExp(r'backups/ovapos-auto-\d{8}-\d{6}\.db')));
    expect(manual.backup!.path, matches(RegExp(r'backups/ovapos-backup-\d{8}-\d{6}\.db')));
  });
}
