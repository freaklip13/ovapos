import 'package:drift/drift.dart';

import '_common.dart';
import 'identity.dart';

/// A.7 Tabel sistem: audit, settings, backup, sync, antrean cetak.
class AuditLogs extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get userId => text().nullable().references(Users, #id)();
  TextColumn get aksi => text()();
  TextColumn get entitas => text()();
  TextColumn get entitasId => text()();
  TextColumn get dataSebelum => text().nullable()();
  TextColumn get dataSesudah => text().nullable()();
  TextColumn get reason => text().nullable()();
  TextColumn get perangkat => text()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'audit_logs';
}

class Settings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();
  TextColumn get updatedAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'settings';

  @override
  Set<Column> get primaryKey => {key};
}

class Backups extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get path => text()();
  IntColumn get ukuranBytes => integer().customConstraint('CHECK (ukuran_bytes >= 0)')();
  IntColumn get schemaVersion => integer()();
  TextColumn get checksum => text()();
  TextColumn get jenis => text().customConstraint("CHECK (jenis IN ('lokal', 'drive'))")();
  TextColumn get status => text().customConstraint("CHECK (status IN ('sukses', 'gagal'))")();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();

  @override
  String get tableName => 'backups';
}

class SyncQueue extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get entitas => text()();
  TextColumn get entitasId => text()();
  TextColumn get operasi => text().customConstraint("CHECK (operasi IN ('upsert', 'delete'))")();
  TextColumn get payload => text()();
  TextColumn get idempotencyKey => text().unique()();
  TextColumn get status => text()
      .withDefault(const Constant('pending')).customConstraint("NOT NULL DEFAULT 'pending' NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'sent', 'acked', 'failed'))")();
  IntColumn get retryCount => integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (retry_count >= 0)')();
  TextColumn get lastError => text().nullable()();
  TextColumn get createdAt => text().clientDefault(nowUtcIso)();
  TextColumn get sentAt => text().nullable()();

  @override
  String get tableName => 'sync_queue';
}

class PrintJobs extends Table {
  TextColumn get id => text().clientDefault(newUuid)();

  @override
  Set<Column> get primaryKey => {id};
  TextColumn get tipe => text()
      .customConstraint("CHECK (tipe IN ('struk', 'struk_void', 'kitchen', 'rekap_shift', 'test'))")();
  TextColumn get referensiId => text().nullable()();
  TextColumn get printerTujuan => text()
      .nullable()
      .customConstraint("CHECK (printer_tujuan IS NULL OR printer_tujuan IN ('pelanggan', 'dapur'))")();
  TextColumn get payload => text()();
  TextColumn get status => text()
      .withDefault(const Constant('pending')).customConstraint("NOT NULL DEFAULT 'pending' NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'printing', 'printed', 'failed', 'skipped'))")();
  IntColumn get percobaan =>
      integer().withDefault(const Constant(0)).customConstraint('NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 NOT NULL DEFAULT 0 CHECK (percobaan >= 0 AND percobaan <= 3)')();
  TextColumn get errorTerakhir => text().nullable()();
  TextColumn get dibuatAt => text().clientDefault(nowUtcIso)();
  TextColumn get selesaiAt => text().nullable()();

  @override
  String get tableName => 'print_jobs';
}
