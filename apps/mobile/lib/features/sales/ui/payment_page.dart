import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/calculation_service.dart';
import '../data/checkout_service.dart';
import '../data/payment_method.dart';
import '../state/cart_notifier.dart';

class PaymentPage extends ConsumerStatefulWidget {
  const PaymentPage({super.key});

  @override
  ConsumerState<PaymentPage> createState() => _PaymentPageState();
}

class _PaymentPageState extends ConsumerState<PaymentPage> {
  final List<PaymentInput> _payments = [];
  bool _loading = false;

  int _sum() => _payments.fold(0, (sum, payment) => sum + payment.jumlah);

  List<PaymentMethod> _availableMethods(Map<String, String> settings) {
    return [
      if (settings[SettingsKeys.paymentTunaiEnabled] != 'false') PaymentMethod.tunai,
      if (settings[SettingsKeys.paymentQrisEnabled] != 'false') PaymentMethod.qris,
      if (settings[SettingsKeys.paymentTransferEnabled] != 'false') PaymentMethod.transfer,
      if (settings[SettingsKeys.paymentKartuEnabled] == 'true') PaymentMethod.kartu,
    ];
  }

  Future<void> _addPayment(int remaining, Map<String, String> settings) async {
    if (_payments.length >= 3 || remaining <= 0) {
      return;
    }

    final jumlah = TextEditingController(text: remaining.toString());
    final referensi = TextEditingController();
    PaymentMethod? method = _availableMethods(settings).firstOrNull;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final selected = method;
          final amount = selected == PaymentMethod.tunai
              ? (int.tryParse(jumlah.text.trim()) ?? 0)
              : remaining;

          return AlertDialog(
            title: const Text('Tambah Pembayaran'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final option in _availableMethods(settings))
                        ChoiceChip(
                          label: Text(option.label),
                          selected: method == option,
                          onSelected: (_) => setDialogState(() => method = option),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (selected == PaymentMethod.tunai)
                    TextField(
                      controller: jumlah,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Jumlah dibayar',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  if (selected == PaymentMethod.qris) ...[
                    _QrisInfo(settings: settings),
                    TextField(
                      controller: referensi,
                      decoration: const InputDecoration(
                        labelText: 'Referensi (opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  if (selected == PaymentMethod.transfer) ...[
                    Text('Bank: ${settings[SettingsKeys.paymentBankNama] ?? '-'}'),
                    Text('No. Rek: ${settings[SettingsKeys.paymentBankNomor] ?? '-'}'),
                    Text('a.n. ${settings[SettingsKeys.paymentBankPemilik] ?? '-'}'),
                    const SizedBox(height: 8),
                    TextField(
                      controller: referensi,
                      decoration: const InputDecoration(
                        labelText: 'Referensi transfer (opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  if (selected == PaymentMethod.kartu)
                    TextField(
                      controller: referensi,
                      decoration: const InputDecoration(
                        labelText: 'Approval code',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Text(
                    'Jumlah: ${formatRupiah(amount)}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (selected == PaymentMethod.tunai && amount > remaining)
                    Text(
                      'Kembalian: ${formatRupiah(amount - remaining)}',
                      style: const TextStyle(color: Colors.green),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: selected == null || amount <= 0
                    ? null
                    : () {
                        setState(() {
                          _payments.add(
                            PaymentInput(
                              method: selected,
                              jumlah: amount,
                              referensi: referensi.text.trim().isEmpty ? null : referensi.text.trim(),
                            ),
                          );
                        });
                        Navigator.pop(dialogContext);
                      },
                child: const Text('Tambah'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _finish(
    int total,
    CalculationConfig config, {
    bool allowInsufficientBahan = false,
  }) async {
    final session = ref.read(sessionProvider);
    final user = session.user;
    if (user == null) {
      return;
    }
    setState(() => _loading = true);
    try {
      final shift = await ref.read(shiftRepositoryProvider).findActiveByDevice();
      if (shift == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Buka shift dulu sebelum berjualan.')),
          );
          context.push('/shift/open');
        }
        return;
      }
      final checkout = ref.read(checkoutServiceProvider);
      final tx = await checkout.checkout(
        cart: ref.read(cartProvider),
        payments: _payments,
        kasirId: user.id,
        shiftId: shift.id,
        config: config,
        allowDiscountAboveLimit: session.roleName == 'manager' || session.roleName == 'owner',
        allowInsufficientBahan: allowInsufficientBahan,
      );
      ref.read(cartProvider.notifier).clear();
      if (mounted) {
        context.pushReplacement('/sales/receipt/${tx.id}');
      }
    } on CheckoutException catch (e) {
      if (mounted && e.code == 'bahan_insufficient_warning' && !allowInsufficientBahan) {
        setState(() => _loading = false);
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Stok bahan akan minus'),
            content: Text(e.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Lanjutkan'),
              ),
            ],
          ),
        );
        if (ok == true && mounted) {
          await _finish(total, config, allowInsufficientBahan: true);
        }
        return;
      }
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
    final settings = ref.watch(appSettingsProvider).valueOrNull ?? const <String, String>{};
    final config = ref.watch(calculationConfigProvider).valueOrNull ?? const CalculationConfig();
    final calc = ref.watch(calculationServiceProvider).compute(
          items: cart.items,
          config: config,
          diskonManualPersen: cart.diskonManualPersen,
          diskonManualNominal: cart.diskonManualNominal,
          voucherNominal: cart.voucherDiskon,
        );
    final total = calc.total;
    final remaining = total - _sum();
    final change = remaining < 0 ? -remaining : 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran'),
        leading: IconButton(
          tooltip: 'Kembali ke keranjang',
          icon: const Icon(CupertinoIcons.back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/sales/cart');
            }
          },
        ),
      ),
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
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Text('Sisa tagihan')),
                    Text(
                      formatRupiah(remaining > 0 ? remaining : 0),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                if (change > 0)
                  Text('Kembalian: ${formatRupiah(change)}', style: const TextStyle(color: Colors.green)),
                const SizedBox(height: 8),
                for (final payment in _payments)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(CupertinoIcons.money_dollar),
                    title: Text(payment.method.label),
                    subtitle: payment.referensi == null ? null : Text(payment.referensi!),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(formatRupiah(payment.jumlah)),
                        IconButton(
                          icon: const Icon(CupertinoIcons.xmark),
                          onPressed: () => setState(() => _payments.remove(payment)),
                        ),
                      ],
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: _payments.length >= 3 || remaining <= 0
                      ? null
                      : () => _addPayment(remaining, settings),
                  icon: const Icon(CupertinoIcons.add),
                  label: const Text('Tambah Pembayaran'),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: (_payments.isNotEmpty && remaining <= 0 && !_loading)
                        ? () => _finish(total, config)
                        : null,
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

class _QrisInfo extends ConsumerWidget {
  const _QrisInfo({required this.settings});

  final Map<String, String> settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final merchant = settings[SettingsKeys.qrisMerchantName];
    final path = settings[SettingsKeys.paymentQrisStaticImage];
    return Column(
      children: [
        if (merchant != null && merchant.isNotEmpty) Text(merchant),
        if (path != null && path.isNotEmpty)
          FutureBuilder<File?>(
            future: ref.watch(imageServiceProvider).resolveImage(path),
            builder: (context, snapshot) {
              final file = snapshot.data;
              if (file == null) return const Text('QRIS belum tersedia.');
              return Image.file(file, height: 160, fit: BoxFit.contain);
            },
          )
        else
          const Text('QRIS belum diatur.'),
        const SizedBox(height: 8),
      ],
    );
  }
}
