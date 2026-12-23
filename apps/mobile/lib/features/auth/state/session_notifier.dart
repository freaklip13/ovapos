import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import 'session_state.dart';

final hasOwnerProvider = StateProvider<bool>((ref) => false);

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);

class SessionNotifier extends Notifier<SessionState> {
  static const String userIdKey = 'session.user_id';
  static const String lastActivityKey = 'session.last_activity';

  @override
  SessionState build() => const SessionState();

  Future<bool> login(String username, String pin) async {
    state = state.copyWith(isLoading: true);
    final user = await ref.read(authRepositoryProvider).authenticate(username, pin);
    if (user == null) {
      state = state.copyWith(isLoading: false, clearUser: true);
      return false;
    }

    await ref.read(authRepositoryProvider).updateLastLogin(user.id);
    final now = DateTime.now();
    await ref.read(settingsRepositoryProvider).set(userIdKey, user.id);
    await ref.read(settingsRepositoryProvider).set(lastActivityKey, now.toUtc().toIso8601String());
    final access = await _accessFor(user);
    state = SessionState(
      user: user,
      lastActivity: now,
      permissions: access.permissions,
      roleName: access.roleName,
    );
    return true;
  }

  Future<({String? roleName, Set<String> permissions})> _accessFor(User user) async {
    final roleName = await ref.read(authRepositoryProvider).roleNameById(user.roleId);
    final permissions = roleName == null
        ? <String>{}
        : await ref.read(permissionServiceProvider).codesForRole(roleName);
    return (roleName: roleName, permissions: permissions);
  }

  Future<void> logout() async {
    final settings = ref.read(settingsRepositoryProvider);
    await settings.remove(userIdKey);
    await settings.remove(lastActivityKey);
    state = const SessionState();
  }

  void markActivity() {
    if (state.user == null) {
      return;
    }
    state = state.copyWith(lastActivity: DateTime.now());
  }

  Future<bool> restoreSession({int timeoutMinutes = 15}) async {
    final settings = ref.read(settingsRepositoryProvider);
    final userId = await settings.get(userIdKey);
    final rawActivity = await settings.get(lastActivityKey);
    if (userId == null || rawActivity == null) {
      return false;
    }

    final lastActivity = DateTime.tryParse(rawActivity)?.toLocal();
    if (lastActivity == null) {
      return false;
    }

    final rawTimeout = await settings.get('session.idle_timeout_menit');
    final timeout = int.tryParse(rawTimeout ?? '') ?? timeoutMinutes;
    if (DateTime.now().difference(lastActivity).inMinutes >= timeout) {
      await logout();
      return false;
    }

    final user = await ref.read(authRepositoryProvider).getById(userId);
    if (user == null || !user.isActive || user.deletedAt != null) {
      await logout();
      return false;
    }

    final access = await _accessFor(user);
    state = SessionState(
      user: user,
      lastActivity: lastActivity,
      permissions: access.permissions,
      roleName: access.roleName,
    );
    return true;
  }

  bool isExpired({int timeoutMinutes = 15}) {
    final last = state.lastActivity;
    if (last == null) {
      return false;
    }
    return DateTime.now().difference(last).inMinutes >= timeoutMinutes;
  }
}
