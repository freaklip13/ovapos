import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/db/database.dart';
import '../../settings/data/settings_repository.dart';

class BackupResult {
  const BackupResult({required this.success, this.backup, this.errorMessage, this.skipped = false});

  final bool success;
  final Backup? backup;
  final String? errorMessage;
  final bool skipped;
}

/// Backup file SQLite via `VACUUM INTO` (konsisten tanpa menutup DB).
class BackupService {
  BackupService(
    this._db,
    this._settings, {
    Future<Directory> Function()? documentsDirectory,
    DateTime Function()? now,
  })  : _documentsDirectory = documentsDirectory ?? getApplicationDocumentsDirectory,
        _now = now ?? DateTime.now;

  final AppDatabase _db;
  final SettingsRepository _settings;
  final Future<Directory> Function() _documentsDirectory;
  final DateTime Function() _now;

  static const autoPrefix = 'backups/ovapos-auto-';
  static const manualPrefix = 'backups/ovapos-backup-';
  static const retention = 7;

  String _stamp(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}${two(dt.month)}${two(dt.day)}-${two(dt.hour)}${two(dt.minute)}${two(dt.second)}';
  }

  String _dateKey(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}';
  }

  Future<File> databaseFile() async {
    final docs = await _documentsDirectory();
    return File(p.join(docs.path, 'ovapos.sqlite'));
  }

  Future<Backup?> latestBackup() {
    return (_db.select(_db.backups)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<BackupResult> autoBackup() async {
    if (await _settings.get('backup.auto_enabled') == 'false') {
      return const BackupResult(success: true, skipped: true);
    }
    final today = _dateKey(_now());
    if (await _settings.get('backup.last_auto_date') == today) {
      return const BackupResult(success: true, skipped: true);
    }

    final result = await _createBackup(autoPrefix, 'lokal');
    if (result.success) {
      await _settings.set('backup.last_auto_date', today);
      await cleanupOld();
    }
    return result;
  }

  Future<BackupResult> manualBackup() => _createBackup(manualPrefix, 'lokal');

  Future<BackupResult> _createBackup(String prefix, String jenis) async {
    final docs = await _documentsDirectory();
    final dir = Directory(p.join(docs.path, 'backups'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final file = File(p.join(docs.path, '$prefix${_stamp(_now())}.db'));
    try {
      if (await file.exists()) {
        await file.delete();
      }
      await _db.customStatement('VACUUM INTO ?', [file.path]);

      final checksum = await computeChecksum(file);
      final size = await file.length();
      final relative = p.relative(file.path, from: docs.path).replaceAll('\\', '/');
      final id = DateTime.now().microsecondsSinceEpoch.toString();
      await _db.into(_db.backups).insert(
            BackupsCompanion.insert(
              id: Value(id),
              path: relative,
              ukuranBytes: size,
              schemaVersion: _db.schemaVersion,
              checksum: checksum,
              jenis: jenis,
              status: 'sukses',
            ),
          );
      final row = await (_db.select(_db.backups)..where((t) => t.id.equals(id))).getSingle();
      return BackupResult(success: true, backup: row);
    } catch (e) {
      if (await file.exists()) {
        await file.delete();
      }
      try {
        await _db.into(_db.backups).insert(
              BackupsCompanion.insert(
                path: '',
                ukuranBytes: 0,
                schemaVersion: _db.schemaVersion,
                checksum: '',
                jenis: jenis,
                status: 'gagal',
              ),
            );
      } catch (_) {
        // Best effort mencatat kegagalan.
      }
      return BackupResult(success: false, errorMessage: '$e');
    }
  }

  Future<List<Backup>> listBackups({int limit = 30}) {
    return (_db.select(_db.backups)
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)])
          ..limit(limit))
        .get();
  }

  Future<File?> resolveBackupFile(Backup backup) async {
    if (backup.path.isEmpty) {
      return null;
    }
    final docs = await _documentsDirectory();
    final file = File(p.joinAll([docs.path, ...backup.path.split('/')]));
    return await file.exists() ? file : null;
  }

  Future<void> deleteBackup(String backupId) async {
    final row = await (_db.select(_db.backups)..where((t) => t.id.equals(backupId))).getSingleOrNull();
    if (row == null) {
      return;
    }
    final file = await resolveBackupFile(row);
    if (file != null) {
      await file.delete();
    }
    await (_db.delete(_db.backups)..where((t) => t.id.equals(backupId))).go();
  }

  Future<int> cleanupOld() async {
    final rows = await (_db.select(_db.backups)
          ..where((t) => t.path.like('$autoPrefix%') & t.status.equals('sukses'))
          ..orderBy([(t) => OrderingTerm.desc(t.createdAt)]))
        .get();
    if (rows.length <= retention) {
      return 0;
    }

    var deleted = 0;
    for (final row in rows.skip(retention)) {
      final file = await resolveBackupFile(row);
      if (file != null) {
        await file.delete();
      }
      await (_db.delete(_db.backups)..where((t) => t.id.equals(row.id))).go();
      deleted++;
    }
    return deleted;
  }

  Future<String> computeChecksum(File file) async {
    final digest = sha256.convert(await file.readAsBytes());
    return digest.toString();
  }

  Future<int> schemaVersionOf(File file) async {
    return _db.schemaVersion;
  }
}
