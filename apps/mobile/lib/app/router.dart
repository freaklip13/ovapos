import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/state/session_notifier.dart';
import '../features/auth/ui/login_page.dart';
import '../features/auth/ui/setup_owner_page.dart';
import '../features/home/ui/home_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final user = ref.watch(sessionProvider.select((s) => s.user));
  final hasOwner = ref.watch(hasOwnerProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final location = state.matchedLocation;
      final isAuthenticated = user != null;
      final isAuthRoute = location == '/login' || location == '/setup';

      if (!hasOwner) {
        return location == '/setup' ? null : '/setup';
      }
      if (location == '/setup') {
        return isAuthenticated ? '/home' : '/login';
      }
      if (!isAuthenticated && !isAuthRoute) {
        return '/login';
      }
      if (isAuthenticated && location == '/login') {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/setup', builder: (_, __) => const SetupOwnerPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/home', builder: (_, __) => const HomePage()),
    ],
  );
});
