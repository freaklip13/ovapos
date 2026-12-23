import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/auth/permission_service.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/db/seed.dart';

import 'helpers/db_helper.dart';

void main() {
  late PermissionService service;
  late AppDatabase db;

  setUpAll(() async {
    db = createInMemoryDb();
    await seedInitialData(db);
    service = PermissionService(db);
  });

  tearDownAll(() => db.close());

  test('owner memiliki product.create', () async {
    expect(await service.hasPermission('owner', 'product.create'), isTrue);
  });

  test('kasir tidak memiliki product.create', () async {
    expect(await service.hasPermission('kasir', 'product.create'), isFalse);
  });

  test('manager memiliki transaction.void', () async {
    expect(await service.hasPermission('manager', 'transaction.void'), isTrue);
  });

  test('kasir tidak memiliki transaction.void (butuh approval PIN manager)', () async {
    expect(await service.hasPermission('kasir', 'transaction.void'), isFalse);
  });
}
