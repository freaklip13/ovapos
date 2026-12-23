/// Transport bytes ke printer. Implementasi BLE ada di
/// `ble_printer_transport.dart`; test memakai transport palsu.
abstract class PrinterTransport {
  bool get isConnected;

  Future<void> write(List<int> bytes);
}

class PrinterDevice {
  const PrinterDevice({
    required this.id,
    required this.name,
    this.rssi = 0,
    this.isConnected = false,
  });

  final String id;
  final String name;
  final int rssi;
  final bool isConnected;
}

/// Kemampuan koneksi printer (scan/connect) di atas [PrinterTransport].
abstract class PrinterConnection implements PrinterTransport {
  Future<List<PrinterDevice>> scan({Duration timeout = const Duration(seconds: 10)});

  Future<void> connect(String deviceId);

  Future<void> disconnect();

  PrinterDevice? get currentDevice;

  Stream<bool> get connectionState;

  /// Coba sambung ulang ke perangkat terakhir (on-demand, bukan loop).
  Future<bool> attemptReconnect();
}

class PrinterException implements Exception {
  const PrinterException(this.message);

  final String message;

  @override
  String toString() => message;
}
