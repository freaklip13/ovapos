import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../data/calculation_service.dart';
import '../state/cart_notifier.dart';
import '../state/cart_state.dart';

class CartPage extends ConsumerStatefulWidget {
  const CartPage({super.key});

  @override
  ConsumerState<CartPage> createState() => _CartPageState();
}

class _CartPageState extends ConsumerState<CartPage> {
  final _voucher = TextEditingController();
  final _diskonPersen = TextEditingController();
  final _diskonNominal = TextEditingController();
  final _catatanPesanan = TextEditingController();

  @override
  void initState() {
    super.initState();
    final cart = ref.read(cartProvider);
    if (cart.diskonManualPersen > 0) {
      _diskonPersen.text = _bpText(cart.diskonManualPersen);
    }
    if (cart.diskonManualNominal > 0) {
      _diskonNominal.text = '${cart.diskonManualNominal}';
    }
    _catatanPesanan.text = cart.catatanPesanan ?? '';
  }

  @override
  void dispose() {
    _voucher.dispose();
    _diskonPersen.dispose();
    _diskonNominal.dispose();
    _catatanPesanan.dispose();
    super.dispose();
  }

  String _bpText(int basisPoint) {
    if (basisPoint % 100 == 0) return '${basisPoint ~/ 100}';
    final whole = basisPoint ~/ 100;
    final fraction = (basisPoint % 100).toString().padLeft(2, '0').replaceFirst(RegExp(r'0+$'), '');
    return '$whole.$fraction';
  }

  int _parsePersenBp(String value) {
    final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
    if (parsed == null || parsed < 0) return 0;
    return (parsed * 100).round();
  }

  void _goCatalog() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/sales');
    }
  }

  Future<void> _pickMeja() async {
    final rows = await ref.read(tableRepositoryProvider).available();
    if (!mounted) return;
    final picked = await showModalBottomSheet<DiningTable>(
      context: context,
      builder: (context) => SafeArea(
        child: rows.isEmpty
            ? const Padding(padding: EdgeInsets.all(24), child: Text('Tidak ada meja kosong.'))
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final table in rows)
                    ListTile(
                      // Tidak ada ikon meja makan khusus di Cupertino; table terdekat.
                      leading: const Icon(CupertinoIcons.table),
                      title: Text(table.nama),
                      subtitle: Text(
                        'Kapasitas ${table.kapasitas}${table.area == null ? '' : ' · ${table.area}'}',
                      ),
                      onTap: () => Navigator.pop(context, table),
                    ),
                ],
              ),
      ),
    );
    if (picked != null) {
      ref.read(cartProvider.notifier).setMejaId(picked.id);
    }
  }

  Future<void> _noteDialog(CartItem item) async {
    final controller = TextEditingController(text: item.catatan ?? '');
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Catatan ${item.namaSnapshot}'),
        content: TextField(
          controller: controller,
          maxLength: 100,
          decoration: const InputDecoration(hintText: 'Contoh: tanpa gula'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('Simpan')),
        ],
      ),
    );
    if (note != null) {
      ref.read(cartProvider.notifier).updateItemNote(item.productId, note);
    }
  }

  Future<void> _applyVoucher() async {
    final kode = _voucher.text.trim();
    if (kode.isEmpty) return;
    final result = await ref
        .read(voucherRepositoryProvider)
        .validate(kode, ref.read(cartProvider).subtotal);
    if (!mounted) return;
    if (!result.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.error ?? 'Voucher tidak valid.')),
      );
      return;
    }
    ref.read(cartProvider.notifier).setVoucher(
          result.detail!.voucher.kode,
          result.diskonNominal,
        );
    _voucher.clear();
  }

  Future<void> _clearCart() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kosongkan pesanan?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Kosongkan')),
        ],
      ),
    );
    if (ok == true) {
      ref.read(cartProvider.notifier).clear();
    }
  }

  bool _canPay(CartState cart) {
    if (cart.isEmpty) return false;
    if (cart.tipeOrder == 'dine_in' && cart.mejaId == null) return false;
    return true;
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

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(CupertinoIcons.back),
          onPressed: _goCatalog,
        ),
        title: const Text('Keranjang'),
        actions: [
          TextButton.icon(
            onPressed: _goCatalog,
            icon: const Icon(CupertinoIcons.add),
            label: const Text('Tambah Produk'),
          ),
        ],
      ),
      body: cart.isEmpty ? _buildEmptyState() : _buildCartBody(cart, calc, config),
      bottomNavigationBar: _buildBottomBar(cart, calc),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.cart,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            const Text(
              'Keranjang kosong. Tap untuk kembali ke katalog.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _goCatalog,
              icon: const Icon(CupertinoIcons.back),
              label: const Text('Ke Katalog'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCartBody(CartState cart, CalculationResult calc, CalculationConfig config) {
    final mejaLabel = cart.mejaId == null ? 'Pilih meja' : 'Meja dipilih';
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
      children: [
        _sectionTitle('Tipe Pesanan'),
        Wrap(
          spacing: 6,
          children: [
            for (final entry in const {'dine_in': 'Dine In', 'take_away': 'Take Away', 'retail': 'Retail'}.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: cart.tipeOrder == entry.key,
                onSelected: (_) => ref.read(cartProvider.notifier).setTipeOrder(entry.key),
              ),
          ],
        ),
        if (cart.tipeOrder == 'dine_in')
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickMeja,
                    icon: const Icon(CupertinoIcons.table),
                    label: Text(mejaLabel),
                  ),
                ),
                if (cart.mejaId != null)
                  IconButton(
                    tooltip: 'Hapus meja',
                    onPressed: () => ref.read(cartProvider.notifier).setMejaId(null),
                    icon: const Icon(CupertinoIcons.xmark),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        _sectionTitle('Sumber Order'),
        Wrap(
          spacing: 6,
          children: [
            for (final entry in const {
              'pos': 'Pos',
              'gofood': 'GoFood',
              'grabfood': 'GrabFood',
              'shopeefood': 'ShopeeFood',
            }.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: cart.sumberOrder == entry.key,
                onSelected: (_) => ref.read(cartProvider.notifier).setSumberOrder(entry.key),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(CupertinoIcons.person),
            title: const Text('Pelanggan Umum'),
            subtitle: const Text('Fitur pelanggan tersedia di M3'),
            trailing: const Chip(
              label: Text('M3'),
              visualDensity: VisualDensity.compact,
            ),
            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Fitur ini tersedia di update berikutnya.')),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _sectionTitle('Item (${cart.itemCount})')),
            IconButton(
              tooltip: 'Kosongkan',
              onPressed: _clearCart,
              icon: const Icon(CupertinoIcons.trash),
            ),
          ],
        ),
        for (final item in cart.items) _buildItem(item),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            initiallyExpanded: (cart.catatanPesanan ?? '').isNotEmpty,
            title: const Text('Catatan pesanan'),
            children: [
              TextField(
                controller: _catatanPesanan,
                maxLines: 2,
                maxLength: 150,
                decoration: const InputDecoration(
                  hintText: 'Contoh: bungkus terpisah',
                  border: OutlineInputBorder(),
                ),
                onChanged: (value) => ref
                    .read(cartProvider.notifier)
                    .setCatatanPesanan(value.trim().isEmpty ? null : value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            title: const Text('Diskon transaksi'),
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _diskonPersen,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(labelText: 'Persen (%)', isDense: true),
                      onChanged: (v) => ref
                          .read(cartProvider.notifier)
                          .setDiskonManualPersen(_parsePersenBp(v)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _diskonNominal,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Nominal (Rp)', isDense: true),
                      onChanged: (v) =>
                          ref.read(cartProvider.notifier).setDiskonManualNominal(int.tryParse(v) ?? 0),
                    ),
                  ),
                ],
              ),
              if (config.exceedsDiscountLimit(
                persen: cart.diskonManualPersen,
                nominal: calc.diskonTransaksiManual,
              ))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Melebihi batas kasir. Butuh approval manager.',
                    style: TextStyle(color: theme.colorScheme.error, fontSize: 12),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Voucher', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                if (cart.voucherKode != null)
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Voucher ${cart.voucherKode}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            Text('-${formatRupiah(cart.voucherDiskon)}'),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Hapus voucher',
                        onPressed: () => ref.read(cartProvider.notifier).clearVoucher(),
                        icon: const Icon(CupertinoIcons.xmark),
                      ),
                    ],
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _voucher,
                          decoration: const InputDecoration(labelText: 'Kode voucher', isDense: true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.tonal(
                        onPressed: _applyVoucher,
                        child: const Text('Cek'),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _summaryRow('Subtotal', calc.subtotal),
                if (calc.diskonTransaksiManual > 0)
                  _summaryRow('Diskon transaksi', -calc.diskonTransaksiManual),
                if (calc.voucherDiscount > 0) _summaryRow('Voucher', -calc.voucherDiscount),
                _summaryRow('Member (M3)', -calc.memberDiscount),
                if (calc.serviceCharge > 0) _summaryRow('Service', calc.serviceCharge),
                if (calc.pajak > 0)
                  _summaryRow(
                    config.tax.tipe == 'inclusive' ? 'Termasuk pajak' : 'Pajak',
                    calc.pajak,
                  ),
                if (calc.pembulatan != 0) _summaryRow('Pembulatan', calc.pembulatan),
                const Divider(),
                Row(
                  children: [
                    Expanded(child: Text('Total', style: theme.textTheme.titleMedium)),
                    Text(
                      formatRupiah(calc.total),
                      style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }

  Widget _buildItem(CartItem item) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.namaSnapshot,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (item.skuSnapshot != null)
                        Text(
                          item.skuSnapshot!,
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus item',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ref.read(cartProvider.notifier).removeItem(item.productId),
                  icon: const Icon(CupertinoIcons.delete),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${formatRupiah(item.hargaJual)} × ${item.qty} = ${formatRupiah(item.subtotal)}',
                  ),
                ),
                IconButton(
                  tooltip: 'Kurangi',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                  padding: EdgeInsets.zero,
                  onPressed: () => ref.read(cartProvider.notifier).updateQty(item.productId, item.qty - 1),
                  icon: const Icon(CupertinoIcons.minus_circled),
                ),
                Text('${item.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                IconButton(
                  tooltip: 'Tambah',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(width: 38, height: 38),
                  padding: EdgeInsets.zero,
                  onPressed: () => ref.read(cartProvider.notifier).updateQty(item.productId, item.qty + 1),
                  icon: const Icon(CupertinoIcons.add_circled),
                ),
              ],
            ),
            if (item.catatan != null && item.catatan!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('Catatan: ${item.catatan}', style: theme.textTheme.bodySmall),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _noteDialog(item),
                icon: const Icon(CupertinoIcons.pencil, size: 16),
                label: Text(item.catatan == null ? 'Tambah catatan' : 'Ubah catatan'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, int value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(formatRupiah(value)),
        ],
      ),
    );
  }

  Widget _buildBottomBar(CartState cart, CalculationResult calc) {
    final missingMeja = cart.tipeOrder == 'dine_in' && cart.mejaId == null && !cart.isEmpty;
    final canPay = _canPay(cart);

    return SafeArea(
      top: false,
      child: Material(
        elevation: 8,
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (missingMeja)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'Pilih meja terlebih dahulu.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Total', style: Theme.of(context).textTheme.labelMedium),
                        Text(
                          formatRupiah(calc.total),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: canPay ? () => context.push('/sales/payment') : null,
                    style: FilledButton.styleFrom(minimumSize: const Size(140, 52)),
                    child: const Text('Bayar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
