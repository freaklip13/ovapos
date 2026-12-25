import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/id.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/bom_service.dart';
import 'widgets/product_image.dart';

class _RecipeDraft {
  _RecipeDraft({this.bahanId, int qty = 1})
      : qty = TextEditingController(text: qty.toString());

  String? bahanId;
  final TextEditingController qty;

  void dispose() => qty.dispose();
}

class ProductFormPage extends ConsumerStatefulWidget {
  const ProductFormPage({super.key, this.productId});

  final String? productId;

  @override
  ConsumerState<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends ConsumerState<ProductFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _sku = TextEditingController();
  final _barcode = TextEditingController();
  final _satuan = TextEditingController(text: 'pcs');
  final _hargaJual = TextEditingController(text: '0');
  final _hargaModal = TextEditingController(text: '0');
  final _stokAwal = TextEditingController(text: '0');
  final _stokMinimum = TextEditingController(text: '0');

  List<Category> _categories = const [];
  List<Product> _bahanList = const [];
  final List<_RecipeDraft> _recipes = [];
  String? _categoryId;
  String _tipe = 'retail';
  bool _trackStock = true;
  bool _isActive = true;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  File? _pickedImage;
  String? _existingImagePath;
  bool _removeImage = false;
  int _currentStock = 0;

  bool get _isEdit => widget.productId != null;
  bool get _isBahan => _tipe == 'bahan';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    for (final c in [_nama, _sku, _barcode, _satuan, _hargaJual, _hargaModal, _stokAwal, _stokMinimum]) {
      c.dispose();
    }
    for (final draft in _recipes) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final productRepo = ref.read(productRepositoryProvider);
    final results = await Future.wait([
      ref.read(categoryRepositoryProvider).list(),
      productRepo.list(),
    ]);
    final categories = results[0] as List<Category>;
    final allProducts = results[1] as List<Product>;
    final bahanList = allProducts
        .where((p) => p.tipe == 'bahan' || p.isBahanBaku)
        .toList();

    Product? product;
    int stock = 0;
    List<RecipeLine> lines = const [];
    if (_isEdit) {
      product = await productRepo.getById(widget.productId!);
      stock = await productRepo.currentStock(widget.productId!);
      lines = await ref.read(bomServiceProvider).getRecipeLines(widget.productId!);
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _categories = categories;
      _bahanList = bahanList;
      _currentStock = stock;
      if (product != null) {
        _nama.text = product.nama;
        _sku.text = product.sku;
        _barcode.text = product.barcode ?? '';
        _satuan.text = product.satuan;
        _hargaJual.text = product.hargaJual.toString();
        _hargaModal.text = product.hargaModal.toString();
        _stokMinimum.text = product.stokMinimum.toString();
        _categoryId = product.categoryId;
        _tipe = product.tipe == 'bahan' || product.isBahanBaku ? 'bahan' : product.tipe;
        _trackStock = product.trackStock;
        _isActive = product.isActive;
        _existingImagePath = product.gambarPath;
      }
      for (final draft in _recipes) {
        draft.dispose();
      }
      _recipes
        ..clear()
        ..addAll([
          for (final line in lines) _RecipeDraft(bahanId: line.bahanId, qty: line.qty),
        ]);
      _loading = false;
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    final file = await ref.read(imageServiceProvider).pickAndCompress(source: source);
    if (file != null && mounted) {
      setState(() {
        _pickedImage = file;
        _removeImage = false;
      });
    }
  }

  void _showImageSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(CupertinoIcons.photo_camera),
              title: const Text('Kamera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(CupertinoIcons.photo_on_rectangle),
              title: const Text('Galeri'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_pickedImage != null || (_existingImagePath != null && !_removeImage))
              ListTile(
                leading: const Icon(CupertinoIcons.delete),
                title: const Text('Hapus Gambar'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    _pickedImage = null;
                    _removeImage = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

  void _onTipeChanged(String? value) {
    final next = value ?? 'retail';
    setState(() {
      _tipe = next;
      if (next == 'bahan') {
        _hargaJual.text = '0';
        _trackStock = true;
        final satuan = _satuan.text.trim();
        if (satuan.isEmpty || satuan == 'pcs') {
          _satuan.text = 'gram';
        }
        for (final draft in _recipes) {
          draft.dispose();
        }
        _recipes.clear();
      }
    });
  }

  void _addRecipe() {
    setState(() => _recipes.add(_RecipeDraft()));
  }

  void _removeRecipe(int index) {
    setState(() {
      _recipes.removeAt(index).dispose();
    });
  }

  int get _recipeHpp {
    var total = 0;
    for (final draft in _recipes) {
      final bahanId = draft.bahanId;
      if (bahanId == null) {
        continue;
      }
      final qty = int.tryParse(draft.qty.text.trim()) ?? 0;
      Product? bahan;
      for (final item in _bahanList) {
        if (item.id == bahanId) {
          bahan = item;
          break;
        }
      }
      if (bahan != null) {
        total += qty * bahan.hargaModal;
      }
    }
    return total;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    // Validasi resep/BOM.
    final recipeInputs = <RecipeInput>[];
    if (!_isBahan) {
      final seen = <String>{};
      for (final draft in _recipes) {
        final bahanId = draft.bahanId;
        if (bahanId == null) {
          _fail('Pilih bahan untuk setiap baris resep atau hapus baris tersebut.');
          return;
        }
        final qty = int.tryParse(draft.qty.text.trim());
        if (qty == null || qty <= 0) {
          _fail('Qty bahan harus angka lebih dari 0.');
          return;
        }
        if (!seen.add(bahanId)) {
          _fail('Bahan yang sama dipilih lebih dari sekali.');
          return;
        }
        recipeInputs.add(RecipeInput(bahanId: bahanId, qty: qty));
      }
    }

    final repo = ref.read(productRepositoryProvider);
    final sku = _sku.text.trim();
    final barcode = _barcode.text.trim();
    if (await repo.isSkuTaken(sku, excludeId: widget.productId)) {
      _fail('SKU sudah dipakai.');
      return;
    }
    if (await repo.isBarcodeTaken(barcode, excludeId: widget.productId)) {
      _fail('Barcode sudah dipakai.');
      return;
    }

    final imageService = ref.read(imageServiceProvider);
    final userId = ref.read(sessionProvider).user?.id;
    final bomService = ref.read(bomServiceProvider);

    try {
      if (_isEdit) {
        var imagePath = _existingImagePath;
        if (_pickedImage != null) {
          await imageService.deleteProductImage(_existingImagePath);
          imagePath = await imageService.saveProductImage(widget.productId!, _pickedImage!);
        } else if (_removeImage) {
          await imageService.deleteProductImage(_existingImagePath);
          imagePath = null;
        }
        await ref.read(databaseProvider).transaction(() async {
          await repo.update(
            widget.productId!,
            _companion(gambarPath: imagePath),
          );
          await bomService.replaceRecipes(widget.productId!, _isBahan ? const [] : recipeInputs);
        });
      } else {
        final id = newId();
        String? imagePath;
        if (_pickedImage != null) {
          try {
            imagePath = await imageService.saveProductImage(id, _pickedImage!);
          } catch (_) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Gagal menyimpan gambar. Produk tetap disimpan tanpa gambar.')),
              );
            }
          }
        }
        await ref.read(databaseProvider).transaction(() async {
          await repo.create(_companion(gambarPath: imagePath), id: id);
          if (_trackStock) {
            await repo.recordInitialStock(
              id,
              int.tryParse(_stokAwal.text.trim()) ?? 0,
              userId: userId,
            );
          }
          await bomService.replaceRecipes(id, _isBahan ? const [] : recipeInputs);
        });
      }

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Produk disimpan.')));
      Navigator.pop(context, true);
    } catch (e) {
      _fail('Gagal menyimpan produk: $e');
    }
  }

  ProductsCompanion _companion({String? gambarPath}) {
    final barcode = _barcode.text.trim();
    final satuan = _satuan.text.trim().isEmpty ? 'pcs' : _satuan.text.trim();
    return ProductsCompanion.insert(
      id: const Value.absent(),
      nama: _nama.text.trim(),
      sku: _sku.text.trim(),
      barcode: Value(barcode.isEmpty ? null : barcode),
      categoryId: Value(_categoryId),
      tipe: Value(_tipe),
      satuan: Value(satuan),
      hargaJual: Value(_isBahan ? 0 : (int.tryParse(_hargaJual.text.trim()) ?? 0)),
      hargaModal: Value(int.tryParse(_hargaModal.text.trim()) ?? 0),
      trackStock: Value(_trackStock),
      stokMinimum: Value(int.tryParse(_stokMinimum.text.trim()) ?? 0),
      gambarPath: Value(gambarPath),
      isActive: Value(_isActive),
      isBahanBaku: Value(_isBahan),
    );
  }

  void _fail(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _saving = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hppLabel =
        'Harga Modal / HPP per ${_satuan.text.trim().isEmpty ? 'satuan' : _satuan.text.trim()}';
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Produk' : 'Tambah Produk')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: InkWell(
                      onTap: _showImageSheet,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          border: Border.all(color: Theme.of(context).colorScheme.outline),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _pickedImage != null
                            ? Image.file(_pickedImage!, fit: BoxFit.cover)
                            : (!_removeImage && _existingImagePath != null)
                                ? ProductImage(path: _existingImagePath, width: 120, height: 120)
                                : const Icon(CupertinoIcons.camera, size: 40),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _nama,
                    maxLength: 100,
                    decoration: const InputDecoration(labelText: 'Nama', border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama wajib diisi.' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _sku,
                    maxLength: 50,
                    decoration: const InputDecoration(labelText: 'SKU', border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'SKU wajib diisi.' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _barcode,
                    maxLength: 50,
                    decoration: const InputDecoration(
                      labelText: 'Barcode (opsional)',
                      border: OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: 'Scan tersedia di Sesi 3',
                        onPressed: null,
                        icon: Icon(CupertinoIcons.qrcode_viewfinder),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    value: _categoryId,
                    decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Tanpa kategori')),
                      for (final category in _categories)
                        DropdownMenuItem(value: category.id, child: Text(category.nama)),
                    ],
                    onChanged: (value) => setState(() => _categoryId = value),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _tipe,
                    decoration: const InputDecoration(labelText: 'Tipe', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'retail', child: Text('Retail')),
                      DropdownMenuItem(value: 'fnb', child: Text('F&B')),
                      DropdownMenuItem(value: 'layanan', child: Text('Layanan')),
                      DropdownMenuItem(value: 'bahan', child: Text('Bahan Baku')),
                    ],
                    onChanged: _onTipeChanged,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _satuan,
                    maxLength: 20,
                    decoration: InputDecoration(
                      labelText: 'Satuan',
                      helperText: _isBahan ? 'Disarankan gram, ml, atau pcs.' : null,
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const Divider(height: 32),
                  if (_isBahan)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(CupertinoIcons.info_circle, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Bahan baku digunakan untuk resep/BOM dan tidak dijual langsung. '
                              'Harga jual diset 0 dan produk tidak muncul di katalog kasir.',
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    _moneyField(_hargaJual, 'Harga Jual'),
                  const SizedBox(height: 8),
                  _moneyField(_hargaModal, hppLabel),
                  const Divider(height: 32),
                  if (_isBahan)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Lacak stok'),
                      subtitle: const Text('Bahan baku wajib dilacak stoknya.'),
                      value: _trackStock,
                      onChanged: (value) => setState(() => _trackStock = value),
                    )
                  else
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Lacak stok'),
                      value: _trackStock,
                      onChanged: (value) => setState(() => _trackStock = value),
                    ),
                  if (_trackStock && !_isEdit) ...[
                    TextFormField(
                      controller: _stokAwal,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Stok awal',
                        helperText: 'Stok awal dicatat sebagai penyesuaian.',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (_trackStock && _isEdit)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Stok saat ini: $_currentStock ${_satuan.text}'),
                      subtitle: const Text('Ubah stok lewat menu Penyesuaian Stok.'),
                    ),
                  TextFormField(
                    controller: _stokMinimum,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Stok minimum', border: OutlineInputBorder()),
                  ),
                  if (!_isBahan) ...[
                    const Divider(height: 32),
                    _buildResepSection(),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Aktif'),
                    value: _isActive,
                    onChanged: (value) => setState(() => _isActive = value),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildResepSection() {
    final totalHpp = _recipeHpp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Resep / Bahan Baku (BOM)',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Opsional. Stok bahan baku dipotong otomatis saat produk terjual.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (_bahanList.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Belum ada bahan baku. Buat produk dengan tipe "Bahan Baku" terlebih dahulu.'),
          ),
        for (var i = 0; i < _recipes.length; i++) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    value: _bahanList.any((b) => b.id == _recipes[i].bahanId)
                        ? _recipes[i].bahanId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Bahan',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      for (final bahan in _bahanList)
                        DropdownMenuItem(
                          value: bahan.id,
                          child: Text('${bahan.nama} (${bahan.satuan})', overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (value) => setState(() => _recipes[i].bahanId = value),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _recipes[i].qty,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: 'Qty',
                      border: const OutlineInputBorder(),
                      isDense: true,
                      suffixText: _satuanForBahan(_recipes[i].bahanId),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus bahan',
                  onPressed: () => _removeRecipe(i),
                  icon: const Icon(CupertinoIcons.delete),
                ),
              ],
            ),
          ),
        ],
        OutlinedButton.icon(
          onPressed: _bahanList.isEmpty ? null : _addRecipe,
          icon: const Icon(CupertinoIcons.add),
          label: const Text('Tambah Bahan'),
        ),
        if (_recipes.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Estimasi HPP resep: ${formatRupiah(totalHpp)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              if (totalHpp > 0)
                TextButton(
                  onPressed: () {
                    setState(() => _hargaModal.text = totalHpp.toString());
                  },
                  child: const Text('Pakai ke Harga Modal'),
                ),
            ],
          ),
        ],
      ],
    );
  }

  String _satuanForBahan(String? bahanId) {
    if (bahanId == null) {
      return '';
    }
    for (final bahan in _bahanList) {
      if (bahan.id == bahanId) {
        return bahan.satuan;
      }
    }
    return '';
  }

  Widget _moneyField(TextEditingController controller, String label) {
    final value = int.tryParse(controller.text.trim()) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          onChanged: (_) => setState(() {}),
          validator: (v) {
            final n = int.tryParse(v?.trim() ?? '');
            if (n == null || n < 0) {
              return 'Harus angka >= 0.';
            }
            return null;
          },
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 4),
          child: Text(formatRupiah(value), style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}
