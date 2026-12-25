import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import 'widgets/product_image.dart';

class ProductListPage extends ConsumerStatefulWidget {
  const ProductListPage({super.key});

  @override
  ConsumerState<ProductListPage> createState() => _ProductListPageState();
}

class _ProductListPageState extends ConsumerState<ProductListPage> {
  List<Product> _products = const [];
  List<Category> _categories = const [];
  Map<String, int> _stock = const {};
  bool _grid = true;
  bool _loading = true;
  String _search = '';
  String? _categoryId;
  bool _noCategory = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadViewPreference();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadViewPreference() async {
    final value = await ref.read(settingsRepositoryProvider).get('ui.product_view');
    if (mounted) {
      setState(() => _grid = value != 'list');
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final productRepo = ref.read(productRepositoryProvider);
    final results = await Future.wait([
      productRepo.list(
        search: _search,
        categoryId: _noCategory ? null : _categoryId,
        noCategory: _noCategory,
      ),
      ref.read(categoryRepositoryProvider).list(),
      productRepo.stockByProduct(),
    ]);
    if (!mounted) {
      return;
    }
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

  Future<void> _open(String location) async {
    final changed = await context.push<bool>(location);
    if (changed == true) {
      await _load();
    }
  }

  Future<void> _delete(Product product) async {
    final repo = ref.read(productRepositoryProvider);
    if (await repo.hasTransactions(product.id)) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Produk pernah terjual'),
          content: const Text('Hanya bisa dinonaktifkan. Nonaktifkan produk?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Nonaktifkan')),
          ],
        ),
      );
      if (ok == true) {
        await repo.setActive(product.id, false);
        await _load();
      }
      return;
    }

    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus produk ${product.nama}?'),
        content: const Text('Produk akan di-soft delete.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await repo.softDelete(product.id);
      await _load();
    }
  }

  Future<void> _toggleView() async {
    setState(() => _grid = !_grid);
    await ref.read(settingsRepositoryProvider).set('ui.product_view', _grid ? 'grid' : 'list');
  }

  @override
  Widget build(BuildContext context) {
    final permissions = ref.watch(sessionProvider.select((s) => s.permissions));
    final canCreate = permissions.contains('product.create');
    final canEdit = permissions.contains('product.edit');
    final canDelete = permissions.contains('product.delete');
    final categoriesById = {for (final c in _categories) c.id: c};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Produk'),
        actions: [
          IconButton(
            tooltip: _grid ? 'Tampilan list' : 'Tampilan grid',
            icon: Icon(_grid ? CupertinoIcons.list_bullet : CupertinoIcons.square_grid_2x2),
            onPressed: _toggleView,
          ),
          if (canCreate)
            IconButton(
              tooltip: 'Tambah produk',
              icon: const Icon(CupertinoIcons.add),
              onPressed: () => _open('/products/new'),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              onChanged: _onSearch,
              decoration: const InputDecoration(
                hintText: 'Cari nama, SKU, atau barcode',
                prefixIcon: Icon(CupertinoIcons.search),
                border: OutlineInputBorder(),
              ),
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
                  selected: _categoryId == null && !_noCategory,
                  onSelected: (_) {
                    setState(() {
                      _categoryId = null;
                      _noCategory = false;
                    });
                    _load();
                  },
                ),
                const SizedBox(width: 8),
                for (final category in _categories) ...[
                  ChoiceChip(
                    label: Text(category.nama),
                    selected: _categoryId == category.id && !_noCategory,
                    onSelected: (_) {
                      setState(() {
                        _categoryId = category.id;
                        _noCategory = false;
                      });
                      _load();
                    },
                  ),
                  const SizedBox(width: 8),
                ],
                ChoiceChip(
                  label: const Text('Tanpa kategori'),
                  selected: _noCategory,
                  onSelected: (_) {
                    setState(() {
                      _categoryId = null;
                      _noCategory = true;
                    });
                    _load();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: _products.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(child: Text('Belum ada produk. Tambah produk pertama.')),
                            ],
                          )
                        : _grid
                            ? GridView.builder(
                                padding: const EdgeInsets.all(12),
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  childAspectRatio: 0.78,
                                ),
                                itemCount: _products.length,
                                itemBuilder: (context, index) {
                                  final product = _products[index];
                                  return _ProductCard(
                                    product: product,
                                    stock: _stock[product.id] ?? 0,
                                    category: categoriesById[product.categoryId],
                                    canEdit: canEdit,
                                    canDelete: canDelete,
                                    image: ProductImage(
                                      path: product.gambarPath,
                                      width: double.infinity,
                                      height: double.infinity,
                                      iconSize: 48,
                                    ),
                                    onTap: () => _open('/products/detail/${product.id}'),
                                    onEdit: () => _open('/products/edit/${product.id}'),
                                    onDelete: () => _delete(product),
                                  );
                                },
                              )
                            : ListView.separated(
                                itemCount: _products.length,
                                separatorBuilder: (_, __) => const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final product = _products[index];
                                  final stock = _stock[product.id] ?? 0;
                                  return ListTile(
                                    leading: SizedBox(
                                      width: 48,
                                      height: 48,
                                      child: ProductImage(path: product.gambarPath, width: 48, height: 48),
                                    ),
                                    title: Text(
                                      product.nama,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      '${product.sku} · ${categoriesById[product.categoryId]?.nama ?? 'Tanpa kategori'}\n'
                                      '${formatRupiah(product.hargaJual)} · Stok: $stock',
                                    ),
                                    isThreeLine: true,
                                    trailing: (canEdit || canDelete)
                                        ? PopupMenuButton<String>(
                                            onSelected: (value) {
                                              if (value == 'edit') {
                                                _open('/products/edit/${product.id}');
                                              } else {
                                                _delete(product);
                                              }
                                            },
                                            itemBuilder: (_) => [
                                              if (canEdit)
                                                const PopupMenuItem(value: 'edit', child: Text('Edit')),
                                              if (canDelete)
                                                const PopupMenuItem(value: 'delete', child: Text('Hapus')),
                                            ],
                                          )
                                        : null,
                                    onTap: () => _open('/products/detail/${product.id}'),
                                  );
                                },
                              ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.stock,
    required this.category,
    required this.canEdit,
    required this.canDelete,
    required this.image,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Product product;
  final int stock;
  final Category? category;
  final bool canEdit;
  final bool canDelete;
  final Widget image;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final habis = product.trackStock && stock <= 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                child: Center(child: image),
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
                  const SizedBox(height: 2),
                  Text(formatRupiah(product.hargaJual)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(child: Text('Stok: $stock', style: Theme.of(context).textTheme.bodySmall)),
                      if (habis)
                        _Badge(label: 'Habis', color: Theme.of(context).colorScheme.error)
                      else if (category != null)
                        Flexible(child: _Badge(label: category!.nama, color: Colors.blueGrey)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, color: color),
      ),
    );
  }
}
