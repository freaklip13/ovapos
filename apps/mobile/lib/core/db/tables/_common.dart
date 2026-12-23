import '../../utils/id.dart';

/// UUID v4 untuk primary key yang dibuat di perangkat.
String newUuid() => newId();

/// Waktu sekarang dalam ISO-8601 UTC (format penyimpanan wajib).
String nowUtcIso() => DateTime.now().toUtc().toIso8601String();
