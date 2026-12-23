import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ovapos/app/router_redirect.dart';

GoRouter _buildRouter({required bool isAuth, required bool hasOwner}) {
  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) => resolveRedirect(
      location: state.matchedLocation,
      isAuthenticated: isAuth,
      hasOwner: hasOwner,
      permissions: const {'product.view'},
    ),
    routes: [
      GoRoute(path: '/setup', builder: (_, __) => const Scaffold(body: Text('setup'))),
      GoRoute(path: '/login', builder: (_, __) => const Scaffold(body: Text('login'))),
      GoRoute(path: '/home', builder: (_, __) => const Scaffold(body: Text('home'))),
      GoRoute(path: '/products', builder: (_, __) => const Scaffold(body: Text('products'))),
    ],
  );
}

void main() {
  testWidgets('cold start "/" dengan sesi login → /home tanpa GoException', (tester) async {
    final router = _buildRouter(isAuth: true, hasOwner: true);
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('cold start "/" tanpa sesi → /login tanpa GoException', (tester) async {
    final router = _buildRouter(isAuth: false, hasOwner: true);
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('login'), findsOneWidget);
  });

  testWidgets('cold start "/" tanpa owner → /setup tanpa GoException', (tester) async {
    final router = _buildRouter(isAuth: false, hasOwner: false);
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('setup'), findsOneWidget);
  });

  testWidgets('deep link /products sebagai guest → /login', (tester) async {
    final router = _buildRouter(isAuth: false, hasOwner: true);
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    router.go('/products');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('login'), findsOneWidget);
  });
}
