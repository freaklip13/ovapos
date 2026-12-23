import 'package:drift/drift.dart';

import '../../../core/db/database.dart';

/// Akses header transaksi. Atomic checkout (item, payment, stok) bukan
/// tanggung jawab repository ini.
class TransactionRepository {
  TransactionRepository(this._db);

  final AppDatabase _db;

  Future<Transaction?> getById(String id) {
    return (_db.select(_db.transactions)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<List<Transaction>> listByDateRange(
    DateTime from,
    DateTime to, {
    String? kasirId,
    String? status,
  }) {
    final query = _db.select(_db.transactions)
      ..where((t) =>
          t.createdAt.isBiggerOrEqualValue(from.toUtc().toIso8601String()) &
          t.createdAt.isSmallerOrEqualValue(to.toUtc().toIso8601String()))
      ..where((t) => t.deletedAt.isNull());
    if (kasirId != null) {
      query.where((t) => t.kasirId.equals(kasirId));
    }
    if (status != null) {
      query.where((t) => t.status.equals(status));
    }
    query.orderBy([(t) => OrderingTerm.desc(t.createdAt)]);
    return query.get();
  }

  Future<void> saveHeader(TransactionsCompanion tx) async {
    await _db.into(_db.transactions).insert(tx);
  }
}
