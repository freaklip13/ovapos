import '../../../core/db/database.dart';

class SessionState {
  const SessionState({
    this.user,
    this.lastActivity,
    this.isLoading = false,
    this.permissions = const {},
    this.roleName,
  });

  final User? user;
  final DateTime? lastActivity;
  final bool isLoading;
  final Set<String> permissions;
  final String? roleName;

  bool get isAuthenticated => user != null;

  SessionState copyWith({
    User? user,
    DateTime? lastActivity,
    bool? isLoading,
    Set<String>? permissions,
    String? roleName,
    bool clearUser = false,
  }) {
    return SessionState(
      user: clearUser ? null : (user ?? this.user),
      lastActivity: lastActivity ?? this.lastActivity,
      isLoading: isLoading ?? this.isLoading,
      permissions: clearUser ? const {} : (permissions ?? this.permissions),
      roleName: clearUser ? null : (roleName ?? this.roleName),
    );
  }
}
