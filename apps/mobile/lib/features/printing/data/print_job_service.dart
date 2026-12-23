import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';

class PrintJobService {
  PrintJobService(this._db);

  final AppDatabase _db;

  Future<String> enqueue({
    required String tipe,
    String? referensiId,
    required String printerTujuan,
    required String payload,
  }) async {
    final id = newId();
    await _db.into(_db.printJobs).insert(
          PrintJobsCompanion.insert(
            id: Value(id),
            tipe: tipe,
            referensiId: Value(referensiId),
            printerTujuan: Value(printerTujuan),
            payload: payload,
          ),
        );
    return id;
  }

  Future<PrintJob?> nextPending() {
    return (_db.select(_db.printJobs)
          ..where((t) => t.status.equals('pending'))
          ..orderBy([(t) => OrderingTerm.asc(t.dibuatAt)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<PrintJob?> getById(String id) {
    return (_db.select(_db.printJobs)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<void> markPrinting(String jobId) => _setStatus(jobId, 'printing');

  Future<void> markPrinted(String jobId) async {
    await (_db.update(_db.printJobs)..where((t) => t.id.equals(jobId))).write(
      PrintJobsCompanion(
        status: const Value('printed'),
        selesaiAt: Value(DateTime.now().toUtc().toIso8601String()),
      ),
    );
  }

  Future<void> markFailed(String jobId, String error) async {
    await (_db.update(_db.printJobs)..where((t) => t.id.equals(jobId))).write(
      PrintJobsCompanion(
        status: const Value('failed'),
        errorTerakhir: Value(error),
        selesaiAt: Value(DateTime.now().toUtc().toIso8601String()),
      ),
    );
  }

  Future<void> markSkipped(String jobId) => _setStatus(jobId, 'skipped');

  Future<void> _setStatus(String jobId, String status) async {
    await (_db.update(_db.printJobs)..where((t) => t.id.equals(jobId))).write(
      PrintJobsCompanion(status: Value(status)),
    );
  }

  /// Menaikkan percobaan. Return true bila masih boleh retry (maks 3 percobaan).
  Future<bool> incrementAttempt(String jobId, String error) async {
    final job = await getById(jobId);
    if (job == null) {
      return false;
    }
    final next = job.percobaan + 1;
    final canRetry = next < 3;
    await (_db.update(_db.printJobs)..where((t) => t.id.equals(jobId))).write(
      PrintJobsCompanion(
        percobaan: Value(next),
        errorTerakhir: Value(error),
        status: Value(canRetry ? 'printing' : 'failed'),
      ),
    );
    return canRetry;
  }

  Future<int> cleanupOld() {
    final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 7)).toIso8601String();
    return (_db.delete(_db.printJobs)
          ..where((t) => t.status.equals('printed') & t.selesaiAt.isSmallerThanValue(cutoff)))
        .go();
  }

  Future<List<PrintJob>> listPending({int limit = 10}) {
    return (_db.select(_db.printJobs)
          ..where((t) => t.status.isIn(['pending', 'failed']))
          ..orderBy([(t) => OrderingTerm.asc(t.dibuatAt)])
          ..limit(limit))
        .get();
  }

  Future<List<PrintJob>> failedForReference(String referenceId) {
    return (_db.select(_db.printJobs)
          ..where((t) => t.referensiId.equals(referenceId) & t.status.equals('failed')))
        .get();
  }

  Future<void> retryFailedForReference(String referenceId) async {
    await (_db.update(_db.printJobs)
          ..where((t) => t.referensiId.equals(referenceId) & t.status.equals('failed')))
        .write(const PrintJobsCompanion(status: Value('pending'), percobaan: Value(0)));
  }

  Future<void> skipFailedForReference(String referenceId) async {
    await (_db.update(_db.printJobs)
          ..where((t) => t.referensiId.equals(referenceId) & t.status.equals('failed')))
        .write(const PrintJobsCompanion(status: Value('skipped')));
  }
}
