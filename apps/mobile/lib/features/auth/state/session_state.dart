import '../../../core/db/database.dart';

class SessionState {
  const SessionState({this.user, this.lastActivity, this.isLoading = false});

  final User? user;
  final DateTime? lastActivity;
  final bool isLoading;

  bool get isAuthenticated => user != null;

  SessionState copyWith({
    User? user,
    DateTime? lastActivity,
    bool? isLoading,
    bool clearUser = false,
  }) {
    return SessionState(
      user: clearUser ? null : (user ?? this.user),
      lastActivity: lastActivity ?? this.lastActivity,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}
