import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../products/ui/widgets/product_image.dart';
import '../data/calculation_service.dart';
import '../state/cart_notifier.dart';
import '../state/cart_state.dart';

class SalesPage extends ConsumerStatefulWidget {
  const SalesPage({super.key});

  @override
  ConsumerState<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends ConsumerState<SalesPage> {
  List<Product> _products = const [];
  List<Category> _categories = const [];
  Map<String, int> _stock = const {};
  bool _loading = true;
  String _search = '';
  String? _categoryId;
  Timer? _debounce;
  final _voucher = TextEditingController();
  final _diskonPersen = TextEditingController();
  final _diskonNominal = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _voucher.dispose();
    _diskonPersen.dispose();
    _diskonNominal.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final productRepo = ref.read(productRepositoryProvider);
    final results = await Future.wait([
      productRepo.list(search: _search, categoryId: _categoryId, excludeBahan: true),
      ref.read(categoryRepositoryProvider).list(),
      productRepo.stockByProduct(),
    ]);
    if (!mounted) return;
    setState(() {
      _products = results[0] as List<Product>;
      _categories = results[1] as List<Category>;
      _stock = results[2] as Map<String, int>;
      _loading = false;
    });
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _search = value;
      _load();
    });
  }

  Future<void> _add(Product product) async {
    final notifier = ref.read(cartProvider.notifier);
    final result = await notifier.addProduct(product);
    if (!mounted) return;
    if (result == CartAddResult.outOfStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stok habis untuk ${product.nama}.')),
      );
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
                      leading: const Icon(Icons.table_restaurant),
                      title: Text(table.nama),
                      subtitle: Text('Kapasitas ${table.kapasitas}${table.area == null ? '' : ' · ${table.area}'}'),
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

  Future<void> _pickSumber() async {
    const options = {'pos': 'Pos', 'gofood': 'GoFood', 'grabfood': 'GrabFood', 'shopeefood': 'ShopeeFood'};
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in options.entries)
              ListTile(
                title: Text(entry.value),
                trailing: ref.read(cartProvider).sumberOrder == entry.key ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, entry.key),
              ),
          ],
        ),
      ),
    );
    if (picked != null) {
      ref.read(cartProvider.notifier).setSumberOrder(picked);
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
        title: const Text('Penjualan'),
        actions: [
          TextButton.icon(
            onPressed: _pickSumber,
            icon: const Icon(Icons.storefront),
            label: Text(cart.sumberOrder.toUpperCase()),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 900;
          final catalog = _buildCatalog();
          final cartPanel = _buildCart(cart, calc, config);
          if (wide) {
            return Row(
              children: [
                Expanded(flex: 3, child: catalog),
                const VerticalDivider(width: 1),
                SizedBox(width: 380, child: cartPanel),
              ],
            );
          }
          return Column(
            children: [
              Expanded(child: catalog),
              const Divider(height: 1),
              SizedBox(height: constraints.maxHeight * 0.5, child: cartPanel),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCatalog() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: _onSearch,
                  decoration: const InputDecoration(
                    hintText: 'Cari produk',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Scan barcode',
                onPressed: () => context.push('/sales/scan'),
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              ChoiceChip(
                label: const Text('Semua'),
                selected: _categoryId == null,
                onSelected: (_) {
                  setState(() => _categoryId = null);
                  _load();
                },
              ),
              const SizedBox(width: 8),
              for (final category in _categories) ...[
                ChoiceChip(
                  label: Text(category.nama),
                  selected: _categoryId == category.id,
                  onSelected: (_) {
                    setState(() => _categoryId = category.id);
                    _load();
                  },
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _products.isEmpty
                  ? const Center(child: Text('Belum ada produk.'))
                  : GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: MediaQuery.sizeOf(context).width > 700 ? 3 : 2,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.82,
                      ),
                      itemCount: _products.length,
                      itemBuilder: (context, index) {
                        final product = _products[index];
                        final stock = _stock[product.id] ?? 0;
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _add(product),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: ColoredBox(
                                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                    child: Center(
                                      child: ProductImage(
                                        path: product.gambarPath,
                                        width: double.infinity,
                                        height: double.infinity,
                                        iconSize: 40,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        product.nama,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      Text(formatRupiah(product.hargaJual)),
                                      Text(
                                        'Stok: $stock',
                                        style: Theme.of(context).textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildCart(CartState cart, CalculationResult calc, CalculationConfig config) {
    final mejaLabel = cart.mejaId == null ? 'Pilih meja' : 'Meja dipilih';

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('Pesanan (${cart.itemCount})', style: Theme.of(context).textTheme.titleMedium),
              ),
              IconButton(
                tooltip: 'Kosongkan',
                onPressed: cart.isEmpty
                    ? null
                    : () async {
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
                      },
                icon: const Icon(Icons.delete_sweep_outlined),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Wrap(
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
        ),
        if (cart.tipeOrder == 'dine_in')
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickMeja,
                    icon: const Icon(Icons.table_restaurant),
                    label: Text(mejaLabel),
                  ),
                ),
                if (cart.mejaId != null)
                  IconButton(
                    onPressed: () => ref.read(cartProvider.notifier).setMejaId(null),
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 4),
        Expanded(
          child: cart.isEmpty
              ? const Center(child: Text('Keranjang kosong. Pilih produk.'))
              : ListView.separated(
                  itemCount: cart.items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final item = cart.items[index];
                    return ListTile(
                      dense: true,
                      title: Text(item.namaSnapshot),
                      subtitle: Text(
                        '${formatRupiah(item.hargaJual)} × ${item.qty}'
                        '${item.catatan == null ? '' : '\n${item.catatan}'}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => ref.read(cartProvider.notifier).updateQty(item.productId, item.qty - 1),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text('${item.qty}'),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => ref.read(cartProvider.notifier).updateQty(item.productId, item.qty + 1),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _noteDialog(item),
                            icon: const Icon(Icons.note_alt_outlined),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => ref.read(cartProvider.notifier).removeItem(item.productId),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Diskon transaksi'),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _diskonPersen,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Persen (%)', isDense: true),
                          onChanged: (v) => ref
                              .read(cartProvider.notifier)
                              .setDiskonManualPersen((int.tryParse(v) ?? 0) * 100),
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
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Melebihi batas kasir. Butuh approval manager.',
                        style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
                      ),
                    ),
                ],
              ),
              if (cart.voucherKode != null)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('Voucher ${cart.voucherKode}'),
                  subtitle: Text('-${formatRupiah(cart.voucherDiskon)}'),
                  trailing: IconButton(
                    onPressed: () => ref.read(cartProvider.notifier).clearVoucher(),
                    icon: const Icon(Icons.close),
                  ),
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
                    IconButton(onPressed: _applyVoucher, icon: const Icon(Icons.check_circle_outline)),
                  ],
                ),
              const Divider(),
              _summaryRow('Subtotal', calc.subtotal),
              if (calc.diskonTransaksiManual > 0)
                _summaryRow('Diskon transaksi', -calc.diskonTransaksiManual),
              if (calc.voucherDiscount > 0) _summaryRow('Voucher', -calc.voucherDiscount),
              if (calc.memberDiscount > 0) _summaryRow('Member', -calc.memberDiscount),
              if (calc.serviceCharge > 0) _summaryRow('Service', calc.serviceCharge),
              if (calc.pajak > 0)
                _summaryRow(config.tax.tipe == 'inclusive' ? 'Termasuk pajak' : 'Pajak', calc.pajak),
              if (calc.pembulatan != 0) _summaryRow('Pembulatan', calc.pembulatan),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(child: Text('Total', style: Theme.of(context).textTheme.titleMedium)),
                  Text(
                    formatRupiah(calc.total),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: cart.isEmpty ? null : () => context.push('/sales/payment'),
                  child: const Text('Bayar'),
                ),
              ),
            ],
          ),
        ),
      ],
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
}
