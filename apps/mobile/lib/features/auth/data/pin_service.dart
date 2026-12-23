import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import 'auth_repository.dart';

class PinException implements Exception {
  const PinException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PinService {
  PinService(this._db, this._auth);

  final AppDatabase _db;
  final AuthRepository _auth;

  Future<void> changeOwnPin({
    required String userId,
    required String currentPin,
    required String newPin,
    required String confirmPin,
  }) async {
    if (newPin.length < 6 || int.tryParse(newPin) == null) {
      throw const PinException('PIN baru minimal 6 digit angka.');
    }
    if (newPin != confirmPin) {
      throw const PinException('Konfirmasi PIN tidak cocok.');
    }
    if (!await _auth.verifyPin(userId, currentPin)) {
      throw const PinException('PIN saat ini salah.');
    }

    await _auth.changePin(userId, newPin);
    await _db.into(_db.auditLogs).insert(
          AuditLogsCompanion.insert(
            userId: Value(userId),
            aksi: 'user.pin_changed',
            entitas: 'users',
            entitasId: userId,
            reason: const Value('User ubah PIN sendiri'),
            perangkat: 'app',
          ),
        );
  }
}
