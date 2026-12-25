import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/di/providers.dart';
import '../state/cart_notifier.dart';
import '../state/cart_state.dart';

class BarcodeScannerPage extends ConsumerStatefulWidget {
  const BarcodeScannerPage({super.key});

  @override
  ConsumerState<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends ConsumerState<BarcodeScannerPage> {
  final MobileScannerController _controller = MobileScannerController();
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled || capture.barcodes.isEmpty) {
      return;
    }
    final code = capture.barcodes.first.rawValue;
    if (code == null || code.isEmpty) {
      return;
    }
    _handled = true;

    final product = await ref.read(productRepositoryProvider).getByBarcode(code);
    if (!mounted) {
      return;
    }
    if (product == null) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Barcode $code tidak dikenali.')),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      _handled = false;
      return;
    }
    if (product.tipe == 'bahan' || product.isBahanBaku) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${product.nama} adalah bahan baku dan tidak dijual langsung.')),
      );
      await Future<void>.delayed(const Duration(seconds: 1));
      _handled = false;
      return;
    }

    final notifier = ref.read(cartProvider.notifier);
    final result = await notifier.addProduct(product);
    if (!mounted) {
      return;
    }
    if (result == CartAddResult.outOfStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stok habis untuk ${product.nama}.')),
      );
      _handled = false;
      return;
    }
    if (result == CartAddResult.requiresConfirmation) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Stok minus'),
          content: Text('Stok ${product.nama} tidak cukup. Lanjutkan?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Lanjutkan')),
          ],
        ),
      );
      if (ok == true) {
        await notifier.addProduct(product, force: true);
      }
    }

    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ditambahkan: ${product.nama}')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Barcode'),
        actions: [
          IconButton(
            tooltip: 'Torch',
            onPressed: () => _controller.toggleTorch(),
            icon: const Icon(CupertinoIcons.bolt_fill),
          ),
          IconButton(
            tooltip: 'Tutup',
            onPressed: () => context.pop(),
            icon: const Icon(CupertinoIcons.xmark),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error, child) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Tidak ada ikon no-photography di Cupertino; pakai camera terdekat.
                    const Icon(CupertinoIcons.camera, size: 48),
                    const SizedBox(height: 8),
                    const Text('Kamera tidak tersedia atau izin kamera ditolak.'),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Buka pengaturan izin kamera di sistem.')),
                      ),
                      child: const Text('Buka Pengaturan'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 260,
              height: 160,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
