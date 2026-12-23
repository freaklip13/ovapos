import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';
import 'backup_service.dart';

class RestoreException implements Exception {
  RestoreException(this.message, {this.recoveredDb});

  final String message;

  /// DB lama yang sudah dibuka kembali setelah rollback (kalau restore sempat
  /// menutup database). UI harus menukar provider ke instance ini.
  final AppDatabase? recoveredDb;

  @override
  String toString() => message;
}

class RestorePreview {
  const RestorePreview({
    required this.backup,
    required this.schemaVersion,
    required this.transactionCount,
    required this.productCount,
    required this.customerCount,
    required this.staffCount,
    required this.isCompatible,
    required this.checksumMatches,
    this.backupCreatedAt,
    this.deviceId,
    this.blocker,
  });

  final Backup? backup;
  final int schemaVersion;
  final int transactionCount;
  final int productCount;
  final int customerCount;
  final int staffCount;
  final DateTime? backupCreatedAt;
  final String? deviceId;
  final bool isCompatible;
  final bool checksumMatches;
  final String? blocker;
}

/// Restore menutup database aktif. Setelah restore sukses, UI WAJIB
/// mengarahkan pengguna menutup/membuka ulang aplikasi (state in-memory basi).
class RestoreService {
  RestoreService(
    this._db,
    this._backupService, {
    Future<Directory> Function()? documentsDirectory,
    AppDatabase Function()? openDatabase,
  })  : _documentsDirectory = documentsDirectory ?? getApplicationDocumentsDirectory,
        _openDatabase = openDatabase ?? (() => AppDatabase(driftDatabase(name: 'ovapos')));

  final AppDatabase _db;
  final BackupService _backupService;
  final Future<Directory> Function() _documentsDirectory;
  final AppDatabase Function() _openDatabase;

  Future<File> _databaseFile() async {
    final docs = await _documentsDirectory();
    return File(p.join(docs.path, 'ovapos.sqlite'));
  }

  Future<RestorePreview> preview(String backupId) async {
    final row = await (_db.select(_db.backups)..where((t) => t.id.equals(backupId))).getSingleOrNull();
    if (row == null) {
      throw RestoreException('Backup tidak ditemukan.');
    }
    final file = await _backupService.resolveBackupFile(row);
    if (file == null) {
      throw RestoreException('File backup tidak ditemukan.');
    }
    return _preview(file, row);
  }

  Future<RestorePreview> previewFromFile(File file) => _preview(file, null);

  Future<RestorePreview> _preview(File file, Backup? row) async {
    final currentSchema = _db.schemaVersion;
    var schemaVersion = 0;
    var transactions = 0;
    var products = 0;
    var customers = 0;
    var staff = 0;
    String? deviceId;
    var readable = true;

    Database? sqlite;
    try {
      sqlite = sqlite3.open(file.path, mode: OpenMode.readOnly);
      schemaVersion = sqlite.select('PRAGMA user_version').first.values.first as int;

      int count(String table) {
        try {
          return sqlite!.select('SELECT COUNT(*) AS c FROM $table').first['c'] as int;
        } catch (_) {
          return 0;
        }
      }

      transactions = count('transactions');
      products = count('products');
      customers = count('customers');
      staff = count('users');

      try {
        final setting = sqlite.select("SELECT value FROM settings WHERE key = 'device.id'").first;
        deviceId = setting['value'] as String?;
      } catch (_) {
        deviceId = null;
      }
    } catch (_) {
      readable = false;
    } finally {
      sqlite?.dispose();
    }

    var checksumMatches = true;
    if (row != null && row.checksum.isNotEmpty) {
      checksumMatches = await _backupService.computeChecksum(file) == row.checksum;
    }

    String? blocker;
    if (!readable) {
      blocker = 'File rusak atau bukan database.';
    } else if (schemaVersion > currentSchema) {
      blocker = 'Backup dari versi aplikasi lebih baru. Perbarui aplikasi dulu.';
    } else if (!checksumMatches) {
      blocker = 'Checksum tidak cocok. File mungkin rusak.';
    }

    return RestorePreview(
      backup: row,
      schemaVersion: schemaVersion,
      transactionCount: transactions,
      productCount: products,
      customerCount: customers,
      staffCount: staff,
      backupCreatedAt: row == null ? null : DateTime.tryParse(row.createdAt),
      deviceId: deviceId,
      isCompatible: blocker == null,
      checksumMatches: checksumMatches,
      blocker: blocker,
    );
  }

  Future<bool> _hasRestorePermission(String userId) async {
    final user = await (_db.select(_db.users)..where((t) => t.id.equals(userId))).getSingleOrNull();
    if (user == null) {
      return false;
    }
    final permission = await (_db.select(_db.permissions)
          ..where((t) => t.roleId.equals(user.roleId) & t.code.equals('backup.restore')))
        .getSingleOrNull();
    return permission != null;
  }

  Future<AppDatabase> restore(
    String backupId, {
    required String approverUserId,
    required bool cartIsEmpty,
  }) async {
    final row = await (_db.select(_db.backups)..where((t) => t.id.equals(backupId))).getSingleOrNull();
    if (row == null) {
      throw RestoreException('Backup tidak ditemukan.');
    }
    final file = await _backupService.resolveBackupFile(row);
    if (file == null) {
      throw RestoreException('File backup tidak ditemukan.');
    }
    return _restoreFile(
      file,
      row: row,
      approverUserId: approverUserId,
      cartIsEmpty: cartIsEmpty,
    );
  }

  Future<AppDatabase> restoreFromFile(
    File file, {
    required String approverUserId,
    required bool cartIsEmpty,
  }) {
    return _restoreFile(file, approverUserId: approverUserId, cartIsEmpty: cartIsEmpty);
  }

  Future<AppDatabase> _restoreFile(
    File backupFile, {
    Backup? row,
    required String approverUserId,
    required bool cartIsEmpty,
  }) async {
    final preview = await _preview(backupFile, row);
    if (!preview.isCompatible) {
      throw RestoreException(preview.blocker ?? 'Backup tidak kompatibel.');
    }
    if (!cartIsEmpty) {
      throw RestoreException('Batalkan pesanan di keranjang sebelum restore.');
    }

    final activeShift = await (_db.select(_db.shifts)
          ..where((t) => t.status.equals('open'))
          ..limit(1))
        .getSingleOrNull();
    if (activeShift != null) {
      throw RestoreException('Tutup shift dulu sebelum restore.');
    }
    if (!await _hasRestorePermission(approverUserId)) {
      throw RestoreException('Hanya owner yang bisa restore backup.');
    }

    final safety = await _backupService.manualBackup();
    if (!safety.success) {
      throw RestoreException('Gagal membuat backup keselamatan. Restore dibatalkan.');
    }

    final dbFile = await _databaseFile();
    final safetyCopy = File('${dbFile.path}.pre-restore');
    final wal = File('${dbFile.path}-wal');
    final shm = File('${dbFile.path}-shm');

    await _db.close();

    AppDatabase? opened;
    try {
      await dbFile.copy(safetyCopy.path);
      if (await wal.exists()) await wal.delete();
      if (await shm.exists()) await shm.delete();
      await backupFile.copy(dbFile.path);

      final check = sqlite3.open(dbFile.path);
      try {
        final integrity = check.select('PRAGMA integrity_check').first.values.first;
        if (integrity != 'ok') {
          throw RestoreException('Database rusak setelah restore.');
        }
        try {
          final now = DateTime.now().toUtc().toIso8601String();
          check.execute(
            'INSERT INTO audit_logs (id, user_id, aksi, entitas, entitas_id, data_sebelum, data_sesudah, reason, perangkat, created_at) '
            'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
            [
              newId(),
              approverUserId,
              'backup.restore',
              'system',
              'restore',
              jsonEncode({'source': backupFile.path}),
              jsonEncode({'schema_version': preview.schemaVersion}),
              'Restore dari backup',
              'restore',
              now,
            ],
          );
        } catch (_) {
          // Skema backup lama mungkin belum punya kolom audit terbaru.
        }
        check.execute(
          "DELETE FROM settings WHERE key IN ('session.user_id', 'session.last_activity')",
        );
      } finally {
        check.dispose();
      }

      opened = _openDatabase();
      await opened.customSelect('PRAGMA user_version').get();
      return opened;
    } catch (e) {
      await opened?.close();
      if (await safetyCopy.exists()) {
        if (await wal.exists()) await wal.delete();
        if (await shm.exists()) await shm.delete();
        await safetyCopy.copy(dbFile.path);
      }

      AppDatabase? recovered;
      try {
        recovered = _openDatabase();
        await recovered.customSelect('PRAGMA user_version').get();
      } catch (_) {
        recovered = null;
      }
      throw RestoreException(
        'Restore gagal: $e. Data lama dipulihkan.',
        recoveredDb: recovered,
      );
    }
  }
}
