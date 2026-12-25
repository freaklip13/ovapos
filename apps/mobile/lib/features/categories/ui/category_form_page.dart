import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';

const Map<String, Color> _palette = {
  '#EF4444': Colors.red,
  '#F97316': Colors.orange,
  '#EAB308': Colors.yellow,
  '#22C55E': Colors.green,
  '#3B82F6': Colors.blue,
  '#8B5CF6': Colors.purple,
  '#EC4899': Colors.pink,
  '#6B7280': Colors.grey,
};

class CategoryFormPage extends ConsumerStatefulWidget {
  const CategoryFormPage({super.key, this.categoryId});

  final String? categoryId;

  @override
  ConsumerState<CategoryFormPage> createState() => _CategoryFormPageState();
}

class _CategoryFormPageState extends ConsumerState<CategoryFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _urutan = TextEditingController(text: '0');
  String? _warna = '#3B82F6';
  bool _isActive = true;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.categoryId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final row = await ref.read(categoryRepositoryProvider).getById(widget.categoryId!);
    if (!mounted) {
      return;
    }
    if (row != null) {
      _nama.text = row.nama;
      _urutan.text = row.urutan.toString();
      _warna = row.warnaLabel;
      _isActive = row.isActive;
    }
    setState(() => _loading = false);
  }

  @override
  void dispose() {
    _nama.dispose();
    _urutan.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });

    final repo = ref.read(categoryRepositoryProvider);
    final nama = _nama.text.trim();
    if (await repo.isNameTaken(nama, excludeId: widget.categoryId)) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Nama kategori sudah dipakai.';
        });
      }
      return;
    }

    final urutan = int.parse(_urutan.text.trim());
    if (_isEdit) {
      await repo.update(
        widget.categoryId!,
        nama: nama,
        urutan: urutan,
        warnaLabel: _warna,
        isActive: _isActive,
      );
    } else {
      await repo.create(nama: nama, urutan: urutan, warnaLabel: _warna, isActive: _isActive);
    }

    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Kategori' : 'Tambah Kategori')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _nama,
                      maxLength: 50,
                      decoration: const InputDecoration(labelText: 'Nama', border: OutlineInputBorder()),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Nama wajib diisi.';
                        }
                        if (v.trim().length > 50) {
                          return 'Maksimal 50 karakter.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _urutan,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(labelText: 'Urutan', border: OutlineInputBorder()),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        if (n == null || n < 0) {
                          return 'Urutan harus angka ≥ 0.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    const Text('Warna label'),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: _palette.entries.map((entry) {
                        final selected = _warna == entry.key;
                        return InkWell(
                          onTap: () => setState(() => _warna = entry.key),
                          child: CircleAvatar(
                            radius: 18,
                            backgroundColor: entry.value,
                            child: selected ? const Icon(CupertinoIcons.check_mark, color: Colors.white, size: 20) : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Aktif'),
                      value: _isActive,
                      onChanged: (v) => setState(() => _isActive = v),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Batal'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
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
                  ],
                ),
              ),
            ),
    );
  }
}
