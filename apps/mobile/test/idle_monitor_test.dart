import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/auth/idle_monitor.dart';

void main() {
  test('onIdle dipanggil setelah timeout', () async {
    var called = false;
    final monitor = IdleMonitor(
      timeout: const Duration(milliseconds: 50),
      onIdle: () => called = true,
    )..start();

    await Future<void>.delayed(const Duration(milliseconds: 120));

    expect(called, isTrue);
    monitor.dispose();
  });
}
