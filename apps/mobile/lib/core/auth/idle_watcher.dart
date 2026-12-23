import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../di/providers.dart';
import '../../features/auth/state/session_notifier.dart';
import 'idle_monitor.dart';

/// Mereset timer idle pada setiap interaksi dan logout saat timeout.
class IdleWatcher extends ConsumerStatefulWidget {
  const IdleWatcher({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<IdleWatcher> createState() => _IdleWatcherState();
}

class _IdleWatcherState extends ConsumerState<IdleWatcher> {
  IdleMonitor? _monitor;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _configure());
  }

  Future<void> _configure() async {
    final raw = await ref.read(settingsRepositoryProvider).get('session.idle_timeout_menit');
    final minutes = int.tryParse(raw ?? '') ?? 15;
    _monitor = IdleMonitor(
      timeout: Duration(minutes: minutes),
      onIdle: () => unawaited(ref.read(sessionProvider.notifier).logout()),
    )..start();
  }

  void _onActivity() {
    ref.read(sessionProvider.notifier).markActivity();
    _monitor?.markActivity();
  }

  @override
  void dispose() {
    _monitor?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _onActivity(),
      child: widget.child,
    );
  }
}
