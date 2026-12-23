import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/calculation_service.dart';
import '../data/checkout_service.dart';
import '../state/cart_notifier.dart';

class PaymentPage extends ConsumerStatefulWidget {
  const PaymentPage({super.key});

  @override
  ConsumerState<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends ConsumerState<PaymentPage> {
  final _dibayar = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _dibayar.dispose();
    super.dispose();
  }

  int get _paid => int.tryParse(_dibayar.text.trim()) ?? 0;

  Future<void> _pay(int total, CalculationConfig config) async {
    final session = ref.read(sessionProvider);
    final user = session.user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sesi berakhir. Login ulang.')));
      return;
    }
    if (_paid < total) {
      return;
    }

    setState(() => _loading = true);
    try {
      final checkout = ref.read(checkoutServiceProvider);
      final shiftId = await checkout.ensureOpenShift(user.id);
      final tx = await checkout.checkoutTunai(
        cart: ref.read(cartProvider),
        dibayar: _paid,
        kasirId: user.id,
        shiftId: shiftId,
        config: config,
        allowDiscountAboveLimit: session.roleName == 'manager' || session.roleName == 'owner',
      );
      ref.read(cartProvider.notifier).clear();
      if (mounted) {
        context.pushReplacement('/sales/receipt/${tx.id}');
      }
    } on CheckoutException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan transaksi: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final config = ref.watch(calculationConfigProvider).valueOrNull ?? const CalculationConfig();
    final calc = ref.watch(calculationServiceProvider).compute(
          items: cart.items,
          config: config,
          diskonManualPersen: cart.diskonManualPersen,
          diskonManualNominal: cart.diskonManualNominal,
          voucherNominal: cart.voucherDiskon,
        );
    final total = calc.total;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: cart.isEmpty
          ? const Center(child: Text('Keranjang kosong.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        const Text('Total Tagihan'),
                        Text(
                          formatRupiah(total),
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Metode Pembayaran'),
                const SizedBox(height: 8),
                ListTile(
                  selected: true,
                  leading: const Icon(Icons.payments),
                  title: const Text('Tunai'),
                  trailing: const Icon(Icons.check_circle),
                  onTap: () {},
                ),
                for (final label in ['QRIS', 'Transfer Bank', 'Kartu', 'Split Payment'])
                  ListTile(
                    enabled: false,
                    leading: const Icon(Icons.lock_outline),
                    title: Text(label),
                    trailing: const Chip(label: Text('3b')),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _dibayar,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Jumlah dibayar',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 4),
                Text(formatRupiah(_paid), style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => setState(() => _dibayar.text = total.toString()),
                      child: const Text('Uang Pas'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _dibayar.text = '50000'),
                      child: const Text('50.000'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _dibayar.text = '100000'),
                      child: const Text('100.000'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _paid >= total
                      ? 'Kembalian: ${formatRupiah(_paid - total)}'
                      : 'Kurang: ${formatRupiah(total - _paid)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _paid >= total ? Colors.green : Theme.of(context).colorScheme.error,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: (_paid >= total && !_loading) ? () => _pay(total, config) : null,
                    child: _loading
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Selesaikan Pembayaran'),
                  ),
                ),
              ],
            ),
    );
  }
}
