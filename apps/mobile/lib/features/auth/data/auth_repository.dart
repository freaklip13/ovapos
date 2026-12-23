import 'package:bcrypt/bcrypt.dart';
import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';

/// Akses data pengguna dan autentikasi PIN lokal.
class AuthRepository {
  AuthRepository(this._db);

  final AppDatabase _db;

  Future<User?> authenticate(String username, String pin) async {
    final user = await (_db.select(_db.users)
          ..where((t) => t.username.equals(username) & t.isActive.equals(true) & t.deletedAt.isNull()))
        .getSingleOrNull();
    if (user == null || !BCrypt.checkpw(pin, user.pinHash)) {
      return null;
    }
    return user;
  }

  Future<User?> getById(String id) {
    return (_db.select(_db.users)..where((t) => t.id.equals(id))).getSingleOrNull();
  }

  Future<bool> verifyPin(String userId, String pin) async {
    final user = await getById(userId);
    if (user == null) {
      return false;
    }
    return BCrypt.checkpw(pin, user.pinHash);
  }

  Future<void> updateLastLogin(String userId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.users)..where((t) => t.id.equals(userId))).write(
      UsersCompanion(lastLoginAt: Value(now), updatedAt: Value(now)),
    );
  }

  Future<String> createUser({
    required String nama,
    required String username,
    required String pin,
    required String roleId,
  }) async {
    final id = newId();
    await _db.into(_db.users).insert(
          UsersCompanion.insert(
            id: Value(id),
            nama: nama,
            username: username,
            pinHash: BCrypt.hashpw(pin, BCrypt.gensalt()),
            roleId: roleId,
          ),
        );
    return id;
  }

  Future<List<User>> listUsers({String? roleId, bool activeOnly = true}) {
    final query = _db.select(_db.users);
    if (activeOnly) {
      query.where((t) => t.deletedAt.isNull() & t.isActive.equals(true));
    }
    if (roleId != null) {
      query.where((t) => t.roleId.equals(roleId));
    }
    query.orderBy([(t) => OrderingTerm.asc(t.nama)]);
    return query.get();
  }

  Future<void> changePin(String userId, String newPin) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.users)..where((t) => t.id.equals(userId))).write(
      UsersCompanion(
        pinHash: Value(BCrypt.hashpw(newPin, BCrypt.gensalt())),
        updatedAt: Value(now),
      ),
    );
  }

  Future<void> deactivate(String userId) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await (_db.update(_db.users)..where((t) => t.id.equals(userId))).write(
      UsersCompanion(isActive: const Value(false), updatedAt: Value(now)),
    );
  }

  Future<String?> roleIdByName(String nama) async {
    final role = await (_db.select(_db.roles)..where((t) => t.nama.equals(nama))).getSingleOrNull();
    return role?.id;
  }

  Future<String?> roleNameById(String roleId) async {
    final role = await (_db.select(_db.roles)..where((t) => t.id.equals(roleId))).getSingleOrNull();
    return role?.nama;
  }

  Future<bool> hasAnyUser() async {
    final users = await _db.select(_db.users).get();
    return users.isNotEmpty;
  }
}
