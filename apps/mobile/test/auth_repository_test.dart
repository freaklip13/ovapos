import 'package:bcrypt/bcrypt.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/db/seed.dart';
import 'package:ovapos/features/auth/data/auth_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late AuthRepository repo;
  late String userId;

  setUp(() async {
    db = createInMemoryDb();
    await seedInitialData(db);
    repo = AuthRepository(db);
    final roleId = (await repo.roleIdByName('owner'))!;
    userId = await repo.createUser(
      nama: 'Owner',
      username: 'owner',
      pin: '123456',
      roleId: roleId,
    );
  });

  tearDown(() => db.close());

  test('createUser menyimpan hash PIN, bukan plaintext', () async {
    final user = await repo.getById(userId);
    expect(user!.pinHash, isNot('123456'));
    expect(BCrypt.checkpw('123456', user.pinHash), isTrue);
  });

  test('authenticate dengan PIN benar mengembalikan user', () async {
    expect((await repo.authenticate('owner', '123456'))?.id, userId);
  });

  test('authenticate dengan PIN salah mengembalikan null', () async {
    expect(await repo.authenticate('owner', '000000'), isNull);
  });

  test('authenticate username tidak ada mengembalikan null', () async {
    expect(await repo.authenticate('tidak-ada', '123456'), isNull);
  });

  test('user non-aktif tidak bisa login', () async {
    await repo.deactivate(userId);
    expect(await repo.authenticate('owner', '123456'), isNull);
  });

  test('changePin: PIN baru berlaku, PIN lama tidak', () async {
    await repo.changePin(userId, '654321');
    expect(await repo.authenticate('owner', '123456'), isNull);
    expect(await repo.authenticate('owner', '654321'), isNotNull);
  });
}
