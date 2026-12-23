import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/db/seed.dart';
import 'package:ovapos/core/di/providers.dart';
import 'package:ovapos/features/auth/data/auth_repository.dart';
import 'package:ovapos/features/auth/state/session_notifier.dart';
import 'package:ovapos/features/settings/data/settings_repository.dart';

import 'helpers/db_helper.dart';
import 'helpers/test_database_notifier.dart';

void main() {
  late AppDatabase db;
  late ProviderContainer container;
  late SettingsRepository settings;
  late String userId;

  setUp(() async {
    db = createInMemoryDb();
    await seedInitialData(db);
    final auth = AuthRepository(db);
    final roleId = (await auth.roleIdByName('owner'))!;
    userId = await auth.createUser(
      nama: 'Owner',
      username: 'owner',
      pin: '123456',
      roleId: roleId,
    );
    container = ProviderContainer(overrides: [databaseProvider.overrideWith(() => TestDatabaseNotifier(db))]);
    settings = SettingsRepository(db);
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  test('login sukses mengisi state.user', () async {
    final ok = await container.read(sessionProvider.notifier).login('owner', '123456');
    expect(ok, isTrue);
    expect(container.read(sessionProvider).user?.id, userId);
  });

  test('login gagal tidak mengisi state.user', () async {
    final ok = await container.read(sessionProvider.notifier).login('owner', '111111');
    expect(ok, isFalse);
    expect(container.read(sessionProvider).user, isNull);
  });

  test('logout membersihkan state dan settings sesi', () async {
    final notifier = container.read(sessionProvider.notifier);
    await notifier.login('owner', '123456');
    await notifier.logout();

    expect(container.read(sessionProvider).user, isNull);
    expect(await settings.get(SessionNotifier.userIdKey), isNull);
    expect(await settings.get(SessionNotifier.lastActivityKey), isNull);
  });

  test('restoreSession memulihkan sesi bila < 15 menit', () async {
    await settings.set(SessionNotifier.userIdKey, userId);
    await settings.set(
      SessionNotifier.lastActivityKey,
      DateTime.now().subtract(const Duration(minutes: 5)).toUtc().toIso8601String(),
    );

    final ok = await container.read(sessionProvider.notifier).restoreSession();
    expect(ok, isTrue);
    expect(container.read(sessionProvider).user?.id, userId);
  });

  test('restoreSession menolak sesi > 15 menit', () async {
    await settings.set(SessionNotifier.userIdKey, userId);
    await settings.set(
      SessionNotifier.lastActivityKey,
      DateTime.now().subtract(const Duration(minutes: 20)).toUtc().toIso8601String(),
    );

    final ok = await container.read(sessionProvider.notifier).restoreSession();
    expect(ok, isFalse);
    expect(container.read(sessionProvider).user, isNull);
  });

  test('markActivity memperbarui lastActivity', () async {
    final notifier = container.read(sessionProvider.notifier);
    await notifier.login('owner', '123456');
    final before = container.read(sessionProvider).lastActivity;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    notifier.markActivity();
    expect(container.read(sessionProvider).lastActivity!.isAfter(before!), isTrue);
  });

  test('5 kali PIN salah mengunci login sementara', () async {
    final notifier = container.read(sessionProvider.notifier);
    for (var i = 0; i < 5; i++) {
      await notifier.login('owner', '000000');
    }

    expect(await notifier.login('owner', '123456'), isFalse);
  });
}
