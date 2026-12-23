import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/db/seed.dart';
import 'package:ovapos/features/auth/data/auth_repository.dart';
import 'package:ovapos/features/backup/data/backup_service.dart';
import 'package:ovapos/features/backup/data/restore_service.dart';
import 'package:ovapos/features/settings/data/settings_repository.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory dir;
  late File dbFile;
  late AppDatabase db;
  late BackupService backupService;
  late RestoreService restoreService;
  late String ownerId;
  late String kasirId;
  late String backupId;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ovapos_restore_');
    dbFile = File(p.join(dir.path, 'ovapos.sqlite'));
    db = AppDatabase(NativeDatabase(dbFile));
    await seedInitialData(db);

    final auth = AuthRepository(db);
    ownerId = await auth.createUser(
      nama: 'Owner',
      username: 'owner',
      pin: '123456',
      roleId: (await auth.roleIdByName('owner'))!,
    );
    kasirId = await auth.createUser(
      nama: 'Kasir',
      username: 'kasir',
      pin: '123456',
      roleId: (await auth.roleIdByName('kasir'))!,
    );

    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p1'), nama: 'Kopi', sku: 'K-1'),
        );
    await db.into(db.shifts).insert(
          ShiftsCompanion.insert(
            id: const Value('s1'),
            kasirId: ownerId,
            status: const Value('closed'),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('t1'),
            nomor: 'TRX-1',
            kasirId: ownerId,
            shiftId: const Value('s1'),
            status: const Value('paid'),
          ),
        );

    var tick = 0;
    DateTime clock() => DateTime(2026, 12, 23, 10).add(Duration(seconds: tick++));
    backupService = BackupService(
      db,
      SettingsRepository(db),
      documentsDirectory: () async => dir,
      now: clock,
    );
    restoreService = RestoreService(
      db,
      backupService,
      documentsDirectory: () async => dir,
      openDatabase: () => AppDatabase(NativeDatabase(dbFile)),
    );

    final backup = await backupService.manualBackup();
    backupId = backup.backup!.id;

    // Data setelah backup — harus hilang setelah restore.
    await db.into(db.products).insert(
          ProductsCompanion.insert(id: const Value('p2'), nama: 'Teh', sku: 'T-2'),
        );
  });

  tearDown(() async {
    try {
      await db.close();
    } catch (_) {
      // DB mungkin sudah ditutup oleh restore.
    }
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  });

  Future<File> backupFile() async {
    final row = (await backupService.listBackups()).firstWhere((r) => r.id == backupId);
    return (await backupService.resolveBackupFile(row))!;
  }

  test('preview membaca schema, counts, checksum', () async {
    final preview = await restoreService.preview(backupId);
    expect(preview.schemaVersion, 1);
    expect(preview.transactionCount, 1);
    expect(preview.productCount, 1);
    expect(preview.staffCount, 2);
    expect(preview.isCompatible, isTrue);
    expect(preview.checksumMatches, isTrue);
    expect(preview.backup?.id, backupId);
  });

  test('schema lebih baru ditolak (13 B1)', () async {
    final file = await backupFile();
    final sqlite = sqlite3.open(file.path);
    sqlite.execute('PRAGMA user_version = 99');
    sqlite.dispose();

    final preview = await restoreService.preview(backupId);
    expect(preview.isCompatible, isFalse);
    expect(preview.blocker, contains('versi aplikasi lebih baru'));

    await expectLater(
      restoreService.restore(backupId, approverUserId: ownerId, cartIsEmpty: true),
      throwsA(isA<RestoreException>()),
    );
  });

  test('restore ditolak saat shift aktif', () async {
    await (db.update(db.shifts)..where((t) => t.id.equals('s1'))).write(
      const ShiftsCompanion(status: Value('open')),
    );

    await expectLater(
      restoreService.restore(backupId, approverUserId: ownerId, cartIsEmpty: true),
      throwsA(isA<RestoreException>()),
    );
  });

  test('restore ditolak saat keranjang berisi', () async {
    await expectLater(
      restoreService.restore(backupId, approverUserId: ownerId, cartIsEmpty: false),
      throwsA(isA<RestoreException>()),
    );
  });

  test('restore ditolak untuk non-owner', () async {
    await expectLater(
      restoreService.restore(backupId, approverUserId: kasirId, cartIsEmpty: true),
      throwsA(isA<RestoreException>()),
    );
  });

  test('restore sukses: data kembali, safety copy ada, audit tertulis, sesi dihapus', () async {
    await db.into(db.settings).insertOnConflictUpdate(
          SettingsCompanion.insert(key: 'session.user_id', value: ownerId),
        );
    final reopened = await restoreService.restore(
      backupId,
      approverUserId: ownerId,
      cartIsEmpty: true,
    );

    expect(await File('${dbFile.path}.pre-restore').exists(), isTrue);

    try {
      expect((await reopened.select(reopened.products).get()).length, 1);
      expect((await reopened.select(reopened.transactions).get()).length, 1);

      final audit = await reopened.select(reopened.auditLogs).get();
      expect(audit.any((row) => row.aksi == 'backup.restore'), isTrue);

      final session = await (reopened.select(reopened.settings)
            ..where((t) => t.key.equals('session.user_id')))
          .getSingleOrNull();
      expect(session, equals(null));
    } finally {
      await reopened.close();
    }
  });

  test('checksum mismatch ditolak', () async {
    final file = await backupFile();
    await file.writeAsBytes([...(await file.readAsBytes()), 0]);

    final preview = await restoreService.preview(backupId);
    expect(preview.checksumMatches, isFalse);
    expect(preview.blocker, contains('Checksum'));

    await expectLater(
      restoreService.restore(backupId, approverUserId: ownerId, cartIsEmpty: true),
      throwsA(isA<RestoreException>()),
    );
  });

  test('file rusak ditolak dan DB lama tetap utuh', () async {
    final file = await backupFile();
    await file.writeAsString('bukan database sqlite');

    final preview = await restoreService.preview(backupId);
    expect(preview.isCompatible, isFalse);
    expect(preview.blocker, contains('rusak'));

    await expectLater(
      restoreService.restore(backupId, approverUserId: ownerId, cartIsEmpty: true),
      throwsA(isA<RestoreException>()),
    );
    expect((await db.select(db.products).get()).length, 2);
  });
}
