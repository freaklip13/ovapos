/// Transport bytes ke printer. Implementasi BLE menyusul (3c-ii);
/// test memakai transport palsu.
abstract class PrinterTransport {
  bool get isConnected;

  Future<void> write(List<int> bytes);
}
