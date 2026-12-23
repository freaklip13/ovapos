import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/id.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import 'widgets/product_image.dart';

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
  String? _categoryId;
  String _tipe = 'retail';
  bool _trackStock = true;
  bool _isActive = true;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  File? _pickedImage;
  String? _existingImagePath;
  bool _removeImage = false;
  int _currentStock = 0;

  bool get _isEdit => widget.productId != null;

  @override
  void initState() {
    super.initState();
    _loadCategories();
    if (_isEdit) {
      _loadProduct();
    }
  }

  @override
  void dispose() {
    for (final c in [_nama, _sku, _barcode, _satuan, _hargaJual, _hargaModal, _stokAwal, _stokMinimum]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final rows = await ref.read(categoryRepositoryProvider).list();
    if (mounted) {
      setState(() => _categories = rows);
    }
  }

  Future<void> _loadProduct() async {
    setState(() => _loading = true);
    final repo = ref.read(productRepositoryProvider);
    final product = await repo.getById(widget.productId!);
    final stock = await repo.currentStock(widget.productId!);
    if (!mounted) {
      return;
    }
    if (product != null) {
      _nama.text = product.nama;
      _sku.text = product.sku;
      _barcode.text = product.barcode ?? '';
      _satuan.text = product.satuan;
      _hargaJual.text = product.hargaJual.toString();
      _hargaModal.text = product.hargaModal.toString();
      _stokMinimum.text = product.stokMinimum.toString();
      _categoryId = product.categoryId;
      _tipe = product.tipe;
      _trackStock = product.trackStock;
      _isActive = product.isActive;
      _existingImagePath = product.gambarPath;
      _currentStock = stock;
    }
    setState(() => _loading = false);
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
              leading: const Icon(Icons.photo_camera),
              title: const Text('Kamera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galeri'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_pickedImage != null || (_existingImagePath != null && !_removeImage))
              ListTile(
                leading: const Icon(Icons.delete_outline),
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

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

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
        await repo.update(
          widget.productId!,
          _companion(gambarPath: imagePath),
        );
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
    return ProductsCompanion.insert(
      id: const Value.absent(),
      nama: _nama.text.trim(),
      sku: _sku.text.trim(),
      barcode: Value(barcode.isEmpty ? null : barcode),
      categoryId: Value(_categoryId),
      tipe: Value(_tipe),
      satuan: Value(_satuan.text.trim().isEmpty ? 'pcs' : _satuan.text.trim()),
      hargaJual: Value(int.tryParse(_hargaJual.text.trim()) ?? 0),
      hargaModal: Value(int.tryParse(_hargaModal.text.trim()) ?? 0),
      trackStock: Value(_trackStock),
      stokMinimum: Value(int.tryParse(_stokMinimum.text.trim()) ?? 0),
      gambarPath: Value(gambarPath),
      isActive: Value(_isActive),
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
                                : const Icon(Icons.add_a_photo_outlined, size: 40),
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
                        icon: Icon(Icons.qr_code_scanner),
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
                    onChanged: (value) => setState(() => _tipe = value ?? 'retail'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _satuan,
                    maxLength: 20,
                    decoration: const InputDecoration(labelText: 'Satuan', border: OutlineInputBorder()),
                  ),
                  const Divider(height: 32),
                  _moneyField(_hargaJual, 'Harga Jual'),
                  const SizedBox(height: 8),
                  _moneyField(_hargaModal, 'Harga Modal / HPP'),
                  const Divider(height: 32),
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
              return 'Harus angka ≥ 0.';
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
