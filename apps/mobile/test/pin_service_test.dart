import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/db/seed.dart';
import 'package:ovapos/features/auth/data/auth_repository.dart';
import 'package:ovapos/features/auth/data/pin_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late AuthRepository auth;
  late PinService service;
  late String userId;

  setUp(() async {
    db = createInMemoryDb();
    await seedInitialData(db);
    auth = AuthRepository(db);
    service = PinService(db, auth);
    userId = await auth.createUser(
      nama: 'Owner',
      username: 'owner',
      pin: '123456',
      roleId: (await auth.roleIdByName('owner'))!,
    );
  });

  tearDown(() => db.close());

  test('PIN saat ini salah ditolak', () async {
    expect(
      () => service.changeOwnPin(
        userId: userId,
        currentPin: '000000',
        newPin: '654321',
        confirmPin: '654321',
      ),
      throwsA(isA<PinException>()),
    );
  });

  test('PIN baru kurang dari 6 digit ditolak', () async {
    expect(
      () => service.changeOwnPin(
        userId: userId,
        currentPin: '123456',
        newPin: '123',
        confirmPin: '123',
      ),
      throwsA(isA<PinException>()),
    );
  });

  test('konfirmasi tidak cocok ditolak', () async {
    expect(
      () => service.changeOwnPin(
        userId: userId,
        currentPin: '123456',
        newPin: '654321',
        confirmPin: '111111',
      ),
      throwsA(isA<PinException>()),
    );
  });

  test('ubah PIN sukses: PIN baru berlaku, lama tidak', () async {
    await service.changeOwnPin(
      userId: userId,
      currentPin: '123456',
      newPin: '654321',
      confirmPin: '654321',
    );

    expect(await auth.authenticate('owner', '123456'), equals(null));
    expect(await auth.authenticate('owner', '654321'), isNotNull);
  });

  test('audit log user.pin_changed tertulis', () async {
    await service.changeOwnPin(
      userId: userId,
      currentPin: '123456',
      newPin: '654321',
      confirmPin: '654321',
    );

    final audit = await db.select(db.auditLogs).get();
    expect(audit.single.aksi, 'user.pin_changed');
    expect(audit.single.userId, userId);
  });
}
