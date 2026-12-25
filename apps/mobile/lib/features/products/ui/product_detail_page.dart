import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import 'widgets/product_image.dart';

class ProductDetailPage extends ConsumerStatefulWidget {
  const ProductDetailPage({super.key, required this.productId});

  final String productId;

  @override
  ConsumerState<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends ConsumerState<ProductDetailPage> {
  Product? _product;
  Category? _category;
  int _stock = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(productRepositoryProvider);
    final product = await repo.getById(widget.productId);
    final stock = await repo.currentStock(widget.productId);
    Category? category;
    if (product?.categoryId != null) {
      category = await ref.read(categoryRepositoryProvider).getById(product!.categoryId!);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _product = product;
      _category = category;
      _stock = stock;
      _loading = false;
    });
  }

  Future<void> _delete() async {
    final repo = ref.read(productRepositoryProvider);
    final hasTransactions = await repo.hasTransactions(widget.productId);
    if (!mounted) return;

    if (hasTransactions) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Produk pernah terjual'),
          content: const Text(
            'Data tidak bisa dihapus permanen, hanya dinonaktifkan. Nonaktifkan produk?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Nonaktifkan')),
          ],
        ),
      );
      if (ok == true) {
        await repo.setActive(widget.productId, false);
        await _load();
      }
      return;
    }

    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus produk?'),
        content: const Text('Produk akan di-soft delete (deleted_at) dan tidak tampil di daftar.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await repo.softDelete(widget.productId);
      if (mounted) {
        Navigator.pop(context, true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final roleName = ref.watch(sessionProvider.select((s) => s.roleName));
    final permissions = ref.watch(sessionProvider.select((s) => s.permissions));
    final canSeeHpp = roleName == 'manager' || roleName == 'owner';
    final canEdit = permissions.contains('product.edit');
    final canDelete = permissions.contains('product.delete');

    final product = _product;
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (product == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Produk tidak ditemukan.')),
      );
    }

    final habis = product.trackStock && _stock <= 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(product.nama),
        actions: [
          if (canEdit)
            IconButton(
              tooltip: 'Edit',
              icon: const Icon(CupertinoIcons.pencil),
              onPressed: () async {
                final changed = await context.push<bool>('/products/edit/${product.id}');
                if (changed == true) {
                  await _load();
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: ProductImage(path: product.gambarPath, iconSize: 64),
            ),
          ),
          const SizedBox(height: 12),
          Text(product.nama, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (_category != null) Chip(label: Text(_category!.nama)),
              if (habis) const Chip(label: Text('Habis')),
              if (!product.isActive) const Chip(label: Text('Nonaktif')),
            ],
          ),
          const SizedBox(height: 8),
          _row('SKU', product.sku),
          _row('Barcode', product.barcode ?? '-'),
          _row('Tipe', product.tipe),
          _row('Satuan', product.satuan),
          _row('Harga Jual', formatRupiah(product.hargaJual)),
          if (canSeeHpp) _row('Harga Modal / HPP', formatRupiah(product.hargaModal)),
          _row('Stok saat ini', '$_stock ${product.satuan}'),
          _row('Stok minimum', '${product.stokMinimum} ${product.satuan}'),
          _row('Status', product.isActive ? 'Aktif' : 'Nonaktif'),
          if (canDelete) ...[
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _delete,
              icon: const Icon(CupertinoIcons.delete),
              label: const Text('Hapus Produk'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 160, child: Text(label, style: const TextStyle(color: Colors.grey))),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
