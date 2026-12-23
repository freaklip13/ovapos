import 'dart:async';
import 'dart:math';

import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import 'printer_transport.dart';

/// Transport printer BLE memakai flutter_blue_plus.
///
/// Hanya BLE; Bluetooth Classic (SPP) dicatat sebagai TODO (butuh package
/// tambahan seperti flutter_bluetooth_serial).
class BlePrinterTransport implements PrinterConnection {
  BluetoothDevice? _device;
  BluetoothCharacteristic? _characteristic;
  String _deviceName = '';
  StreamSubscription<BluetoothConnectionState>? _connectionSub;
  final StreamController<bool> _connectionController = StreamController<bool>.broadcast();

  @override
  bool get isConnected => _device?.isConnected ?? false;

  @override
  PrinterDevice? get currentDevice {
    final device = _device;
    if (device == null) {
      return null;
    }
    return PrinterDevice(
      id: device.remoteId.str,
      name: _deviceName,
      isConnected: device.isConnected,
    );
  }

  @override
  Stream<bool> get connectionState => _connectionController.stream;

  @override
  Future<List<PrinterDevice>> scan({Duration timeout = const Duration(seconds: 10)}) async {
    final found = <String, PrinterDevice>{};
    final subscription = FlutterBluePlus.scanResults.listen((results) {
      for (final result in results) {
        final device = result.device;
        final name = device.platformName.isNotEmpty ? device.platformName : device.advName;
        if (name.isEmpty) {
          continue;
        }
        found[device.remoteId.str] = PrinterDevice(
          id: device.remoteId.str,
          name: name,
          rssi: result.rssi,
          isConnected: device.isConnected,
        );
      }
    });

    await FlutterBluePlus.startScan(timeout: timeout);
    await subscription.cancel();
    await FlutterBluePlus.stopScan();

    final devices = found.values.toList()..sort((a, b) => b.rssi.compareTo(a.rssi));
    return devices;
  }

  @override
  Future<void> connect(String deviceId) async {
    await disconnect();

    final device = BluetoothDevice.fromId(deviceId);
    await device.connect(timeout: const Duration(seconds: 10));

    final services = await device.discoverServices();
    BluetoothCharacteristic? target;
    for (final service in services) {
      for (final characteristic in service.characteristics) {
        if (characteristic.properties.write || characteristic.properties.writeWithoutResponse) {
          target = characteristic;
          break;
        }
      }
      if (target != null) {
        break;
      }
    }

    if (target == null) {
      await device.disconnect();
      throw const PrinterException('Printer tidak mendukung perintah tulis (write).');
    }

    _device = device;
    _characteristic = target;
    _deviceName = device.platformName.isNotEmpty ? device.platformName : device.advName;
    _connectionSub = device.connectionState.listen((state) {
      _connectionController.add(state == BluetoothConnectionState.connected);
    });
  }

  @override
  Future<void> disconnect() async {
    await _connectionSub?.cancel();
    _connectionSub = null;
    final device = _device;
    _device = null;
    _characteristic = null;
    if (device != null && device.isConnected) {
      await device.disconnect();
    }
  }

  @override
  Future<bool> attemptReconnect() async {
    final device = _device;
    if (device == null) {
      return false;
    }
    try {
      await connect(device.remoteId.str).timeout(const Duration(seconds: 3));
      return isConnected;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> write(List<int> bytes) async {
    final device = _device;
    final characteristic = _characteristic;
    if (device == null || characteristic == null || !device.isConnected) {
      throw const PrinterException('Printer terputus.');
    }

    final mtu = device.mtuNow;
    final chunkSize = mtu <= 20 ? 18 : min(mtu - 3, 20);

    for (var offset = 0; offset < bytes.length; offset += chunkSize) {
      final end = min(offset + chunkSize, bytes.length);
      final chunk = bytes.sublist(offset, end);
      try {
        await characteristic.write(chunk, withoutResponse: false, timeout: 5);
      } catch (e) {
        throw PrinterException('Gagal mengirim data: $e');
      }
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }
}
