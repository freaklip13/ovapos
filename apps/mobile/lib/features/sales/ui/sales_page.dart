import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../products/ui/widgets/product_image.dart';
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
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
    var result = await notifier.addProduct(product);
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
      if (ok != true) return;
      result = await notifier.addProduct(product, force: true);
      if (!mounted) return;
    }
    if (result == CartAddResult.outOfStock) return;
    final count = ref.read(cartProvider).itemCount;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Ditambahkan: ${product.nama} ($count)'),
          duration: const Duration(milliseconds: 900),
        ),
      );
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
                trailing: ref.read(cartProvider).sumberOrder == entry.key
                    ? const Icon(CupertinoIcons.check_mark)
                    : null,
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

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Penjualan'),
        actions: [
          TextButton.icon(
            onPressed: _pickSumber,
            // Tidak ada ikon storefront di Cupertino; house terdekat.
            icon: const Icon(CupertinoIcons.house),
            label: Text(cart.sumberOrder.toUpperCase()),
          ),
        ],
      ),
      body: _buildCatalog(),
      bottomNavigationBar: _buildCartBar(cart),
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
                    prefixIcon: Icon(CupertinoIcons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                tooltip: 'Scan barcode',
                onPressed: () => context.push('/sales/scan'),
                icon: const Icon(CupertinoIcons.qrcode_viewfinder),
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
                  : LayoutBuilder(
                      builder: (context, constraints) {
                        final crossAxisCount = constraints.maxWidth >= 900
                            ? 4
                            : constraints.maxWidth >= 600
                                ? 3
                                : 2;
                        return GridView.builder(
                          padding: const EdgeInsets.all(12),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: crossAxisCount,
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
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildCartBar(CartState cart) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Material(
        elevation: 8,
        color: theme.colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: cart.isEmpty
              ? SizedBox(
                  height: 48,
                  child: Center(
                    child: Text(
                      'Keranjang kosong',
                      style: theme.textTheme.bodyMedium?.copyWith(color: theme.disabledColor),
                    ),
                  ),
                )
              : Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => context.push('/sales/cart'),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            '${cart.itemCount} item · ${formatRupiah(cart.subtotal)}',
                            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () => context.push('/sales/cart'),
                      icon: const Icon(CupertinoIcons.cart),
                      label: const Text('Lihat Keranjang'),
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
