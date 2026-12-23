import 'package:drift/drift.dart';

import 'tables/settings.dart';

part 'database.g.dart';

/// Database lokal OvaPOS.
///
/// Skeleton Sesi 0: hanya tabel [Settings]. 34 tabel lain dari
/// docs/02a-drift-schema-v1.sql diimplementasikan pada Sesi 1.
///
/// SQLCipher dan pembukaan database di perangkat akan ditambahkan pada
/// Sesi 1; saat ini executor disuntikkan lewat konstruktor agar mudah diuji.
@DriftDatabase(tables: [Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;
}
