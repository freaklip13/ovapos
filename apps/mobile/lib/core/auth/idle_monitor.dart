import 'dart:async';

/// Timer idle: reset setiap ada aktivitas, memanggil [onIdle] saat habis.
class IdleMonitor {
  IdleMonitor({required this.timeout, required this.onIdle});

  final Duration timeout;
  final void Function() onIdle;

  Timer? _timer;

  void start() => _reset();

  void markActivity() => _reset();

  void _reset() {
    _timer?.cancel();
    _timer = Timer(timeout, onIdle);
  }

  void dispose() => _timer?.cancel();
}
