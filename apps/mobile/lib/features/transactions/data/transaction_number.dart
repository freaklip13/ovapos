import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

/// Nomor transaksi `TRX-YYYYMMDD-XXXX`, sequence per hari.
///
/// Counter dibaca/ditulis langsung ke tabel settings di dalam transaksi DB
/// pemanggil, sehingga rollback tidak memakan nomor.
class TransactionNumberService {
  const TransactionNumberService();

  Future<String> nextNumber(AppDatabase db) async {
    final now = DateTime.now();
    final date =
        '${now.year}${_two(now.month)}${_two(now.day)}';
    const dateKey = 'transaction.counter_date';
    const seqKey = 'transaction.counter_seq';

    final rows = await (db.select(db.settings)..where((t) => t.key.isIn([dateKey, seqKey]))).get();
    final values = {for (final row in rows) row.key: row.value};

    var seq = int.tryParse(values[seqKey] ?? '') ?? 0;
    if (values[dateKey] != date) {
      seq = 1;
    } else {
      seq += 1;
    }

    final updatedAt = DateTime.now().toUtc().toIso8601String();
    for (final entry in {dateKey: date, seqKey: seq.toString()}.entries) {
      await db.into(db.settings).insertOnConflictUpdate(
            SettingsCompanion.insert(key: entry.key, value: entry.value, updatedAt: Value(updatedAt)),
          );
    }

    return 'TRX-$date-${seq.toString().padLeft(4, '0')}';
  }

  String _two(int value) => value.toString().padLeft(2, '0');
}
