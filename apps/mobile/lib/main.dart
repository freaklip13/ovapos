import 'dart:async';

import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/auth/idle_watcher.dart';
import 'core/db/database.dart';
import 'core/db/seed.dart';
import 'core/di/providers.dart';
import 'features/auth/state/session_notifier.dart';
import 'features/backup/data/backup_service.dart';
import 'features/settings/data/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // TODO(Sesi 6.5): ganti ke SQLCipher dengan passphrase dari secure storage.
  final appDatabase = AppDatabase(driftDatabase(name: 'ovapos'));
  await seedInitialData(appDatabase);
  unawaited(_runStartupAutoBackup(appDatabase));
  final hasOwner = (await appDatabase.select(appDatabase.users).get()).isNotEmpty;

  runApp(
    ProviderScope(
      overrides: [
        databaseProvider.overrideWith(() => _InitialDatabaseNotifier(appDatabase)),
        hasOwnerProvider.overrideWith((ref) => hasOwner),
      ],
      child: const OvaPosApp(),
    ),
  );
}

Future<void> _runStartupAutoBackup(AppDatabase db) async {
  try {
    await BackupService(db, SettingsRepository(db)).autoBackup();
  } catch (e) {
    debugPrint('Startup auto-backup failed: $e');
  }
}

class _InitialDatabaseNotifier extends DatabaseNotifier {
  _InitialDatabaseNotifier(this.db);

  final AppDatabase db;

  @override
  AppDatabase build() => db;
}

class OvaPosApp extends ConsumerStatefulWidget {  const OvaPosApp({super.key});

  @override
  ConsumerState<OvaPosApp> createState() => _OvaPosAppState();
}

class _OvaPosAppState extends ConsumerState<OvaPosApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(sessionProvider.notifier).restoreSession());
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return IdleWatcher(
      child: MaterialApp.router(
        title: 'OvaPOS',
        theme: buildAppTheme(),
        routerConfig: router,
        builder: (context, child) {
          // Edge-to-edge Android: pastikan seluruh halaman, dialog, bottom
          // sheet, dan SnackBar tidak tertutup navigation bar sistem.
          return ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SafeArea(
              top: false,
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
      ),
    );
  }
}
