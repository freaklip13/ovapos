import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../auth/state/session_notifier.dart';

class CategoryListPage extends ConsumerStatefulWidget {
  const CategoryListPage({super.key});

  @override
  ConsumerState<CategoryListPage> createState() => _CategoryListPageState();
}

class _CategoryListPageState extends ConsumerState<CategoryListPage> {
  List<Category> _categories = const [];
  Map<String, int> _counts = const {};
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(categoryRepositoryProvider);
    final rows = await repo.list();
    final counts = <String, int>{};
    for (final row in rows) {
      counts[row.id] = await repo.productCount(row.id);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _categories = rows;
      _counts = counts;
      _loading = false;
    });
  }

  Future<void> _delete(Category category) async {
    final count = _counts[category.id] ?? 0;
    final messenger = ScaffoldMessenger.of(context);
    if (count > 0) {
      messenger.showSnackBar(
        SnackBar(content: Text('Tidak bisa dihapus, masih ada $count produk aktif di kategori ini.')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Hapus kategori ${category.nama}?'),
        content: const Text('Kategori akan dinonaktifkan (soft delete).'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(categoryRepositoryProvider).softDelete(category.id);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final canManage = ref.watch(
      sessionProvider.select((s) => s.permissions.contains('category.manage')),
    );
    final filtered = _categories
        .where((c) => c.nama.toLowerCase().contains(_search.trim().toLowerCase()))
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori')),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () async {
                final changed = await context.push<bool>('/categories/new');
                if (changed == true) {
                  await _load();
                }
              },
              icon: const Icon(CupertinoIcons.add),
              label: const Text('Kategori'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (value) => setState(() => _search = value),
              decoration: const InputDecoration(
                hintText: 'Cari kategori',
                prefixIcon: Icon(CupertinoIcons.search),
                border: OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(child: Text('Belum ada kategori. Tambah kategori pertama.')),
                            ],
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final category = filtered[index];
                              return ListTile(
                                leading: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: _parseColor(category.warnaLabel) ?? Colors.grey,
                                ),
                                title: Text(category.nama),
                                subtitle: Text('${_counts[category.id] ?? 0} produk · urutan ${category.urutan}'),
                                trailing: canManage
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(CupertinoIcons.pencil),
                                            onPressed: () async {
                                              final changed =
                                                  await context.push<bool>('/categories/edit/${category.id}');
                                              if (changed == true) {
                                                await _load();
                                              }
                                            },
                                          ),
                                          IconButton(
                                            icon: const Icon(CupertinoIcons.delete),
                                            onPressed: () => _delete(category),
                                          ),
                                        ],
                                      )
                                    : null,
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

Color? _parseColor(String? hex) {
  if (hex == null || hex.length != 7 || !hex.startsWith('#')) {
    return null;
  }
  return Color(int.parse('FF${hex.substring(1)}', radix: 16));
}
