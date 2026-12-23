import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// UUID v4 untuk primary key yang dibuat di perangkat.
String newUuid() => _uuid.v4();

/// Waktu sekarang dalam ISO-8601 UTC (format penyimpanan wajib).
String nowUtcIso() => DateTime.now().toUtc().toIso8601String();
