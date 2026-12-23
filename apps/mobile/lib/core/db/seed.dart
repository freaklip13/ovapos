import 'package:drift/drift.dart';

import '../../core/db/database.dart';
import '../../core/utils/id.dart';

/// Matrix permission dari docs/03-auth-permissions-audit.md.
/// `P` (butuh PIN manager) TIDAK memberi permission langsung ke kasir;
/// aksi P dilakukan lewat alur approval PIN manager (03).
const Map<String, List<String>> _permissionMatrix = {
  'auth.login': ['kasir', 'manager', 'owner'],
  'product.view': ['kasir', 'manager', 'owner'],
  'product.create': ['manager', 'owner'],
  'product.edit': ['manager', 'owner'],
  'product.delete': ['manager', 'owner'],
  'category.manage': ['manager', 'owner'],
  'modifier.manage': ['manager', 'owner'],
  'customer.view': ['kasir', 'manager', 'owner'],
  'customer.manage': ['kasir', 'manager', 'owner'],
  'supplier.manage': ['manager', 'owner'],
  'table.manage': ['manager', 'owner'],
  'stock.view': ['kasir', 'manager', 'owner'],
  'stock.adjust': ['manager', 'owner'],
  'stock.opname': ['manager', 'owner'],
  'purchase.order': ['manager', 'owner'],
  'purchase.receive': ['manager', 'owner'],
  'transaction.create': ['kasir', 'manager', 'owner'],
  'transaction.view.own': ['kasir', 'manager', 'owner'],
  'transaction.view.all': ['manager', 'owner'],
  'transaction.reprint': ['kasir', 'manager', 'owner'],
  'transaction.void': ['manager', 'owner'],
  'transaction.refund': ['manager', 'owner'],
  'transaction.edit': ['manager', 'owner'],
  'transaction.delete': ['manager', 'owner'],
  'discount.apply': ['kasir', 'manager', 'owner'],
  'discount.above_limit': ['manager', 'owner'],
  'shift.open': ['kasir', 'manager', 'owner'],
  'shift.close': ['kasir', 'manager', 'owner'],
  'cash.movement': ['manager', 'owner'],
  'report.sales': ['manager', 'owner'],
  'report.profit': ['manager', 'owner'],
  'report.export': ['manager', 'owner'],
  'audit.view': ['manager', 'owner'],
  'staff.manage': ['owner'],
  'settings.view': ['manager', 'owner'],
  'settings.manage': ['manager', 'owner'],
  'backup.create': ['manager', 'owner'],
  'backup.restore': ['owner'],
  'device.manage': ['manager', 'owner'],
};

/// Seed idempotent: role + permission awal. Tidak membuat user owner.
Future<void> seedInitialData(AppDatabase db) async {
  final owner = await (db.select(db.roles)..where((t) => t.nama.equals('owner'))).getSingleOrNull();
  if (owner != null) {
    return;
  }

  await db.transaction(() async {
    final roleIds = <String, String>{};
    for (final name in ['owner', 'manager', 'kasir']) {
      final id = newId();
      roleIds[name] = id;
      await db.into(db.roles).insert(
            RolesCompanion.insert(id: Value(id), nama: name, isSystem: const Value(true)),
          );
    }

    for (final entry in _permissionMatrix.entries) {
      for (final role in entry.value) {
        await db.into(db.permissions).insert(
              PermissionsCompanion.insert(
                id: Value(newId()),
                roleId: roleIds[role]!,
                code: entry.key,
              ),
            );
      }
    }
  });
}
