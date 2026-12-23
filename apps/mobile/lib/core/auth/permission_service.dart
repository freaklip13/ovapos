import 'package:drift/drift.dart';

import '../db/database.dart';

/// Cek permission berdasarkan role yang tersimpan di tabel.
class PermissionService {
  PermissionService(this._db);

  final AppDatabase _db;
  final Map<String, Set<String>> _cache = {};

  Future<Set<String>> _codesForRole(String roleName) async {
    final cached = _cache[roleName];
    if (cached != null) {
      return cached;
    }
    final query = _db.select(_db.permissions).join([
      innerJoin(_db.roles, _db.roles.id.equalsExp(_db.permissions.roleId)),
    ])
      ..where(_db.roles.nama.equals(roleName));
    final rows = await query.get();
    final codes = rows.map((r) => r.readTable(_db.permissions).code).toSet();
    _cache[roleName] = codes;
    return codes;
  }

  Future<bool> hasPermission(String roleName, String code) async {
    return (await _codesForRole(roleName)).contains(code);
  }

  Future<bool> hasPermissionForUser(User user, String code) async {
    final role = await (_db.select(_db.roles)..where((t) => t.id.equals(user.roleId))).getSingleOrNull();
    if (role == null) {
      return false;
    }
    return hasPermission(role.nama, code);
  }
}
