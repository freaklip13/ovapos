import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: OvaPosApp()));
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
