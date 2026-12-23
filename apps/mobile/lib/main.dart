import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';
import 'core/db/database.dart';
import 'core/di/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // TODO(Sesi 2): ganti ke SQLCipher dengan passphrase dari secure storage.
  final appDatabase = AppDatabase(driftDatabase(name: 'ovapos'));

  runApp(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(appDatabase)],
      child: const OvaPosApp(),
    ),
  );
}

class OvaPosApp extends StatelessWidget {
  const OvaPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'OvaPOS',
      theme: buildAppTheme(),
      routerConfig: appRouter,
    );
  }
}
