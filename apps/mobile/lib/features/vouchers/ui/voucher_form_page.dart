import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';

class VoucherFormPage extends ConsumerStatefulWidget {
  const VoucherFormPage({super.key, this.voucherId});

  final String? voucherId;

  @override
  ConsumerState<VoucherFormPage> createState() => _VoucherFormPageState();
}

class _VoucherFormPageState extends ConsumerState<VoucherFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _kode = TextEditingController();
  final _nama = TextEditingController();
  final _nilai = TextEditingController();
  final _minBelanja = TextEditingController(text: '0');
  final _maxDiskon = TextEditingController();
  final _kuota = TextEditingController();
  final _maksPerPelanggan = TextEditingController(text: '1');

  String _tipe = 'nominal';
  DateTime? _mulai;
  DateTime? _selesai;
  bool _isActive = true;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  bool get _isEdit => widget.voucherId != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final detail = await ref.read(voucherRepositoryProvider).getById(widget.voucherId!);
    if (!mounted) return;
    if (detail != null) {
      _kode.text = detail.voucher.kode;
      _nama.text = detail.discount.nama;
      _tipe = detail.discount.tipe;
      _nilai.text = _tipe == 'persen'
          ? (detail.discount.nilai / 100).toString()
          : detail.discount.nilai.toString();
      _minBelanja.text = detail.discount.minBelanja.toString();
      _maxDiskon.text = detail.discount.maxDiskon?.toString() ?? '';
      _kuota.text = detail.voucher.kuota?.toString() ?? '';
      _maksPerPelanggan.text = detail.voucher.maksPerPelanggan.toString();
      _mulai = _parse(detail.voucher.mulaiAt);
      _selesai = _parse(detail.voucher.selesaiAt);
      _isActive = detail.voucher.isActive;
    }
    setState(() => _loading = false);
  }

  DateTime? _parse(String? iso) => iso == null ? null : DateTime.tryParse(iso)?.toLocal();

  @override
  void dispose() {
    for (final c in [_kode, _nama, _nilai, _minBelanja, _maxDiskon, _kuota, _maksPerPelanggan]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<DateTime?> _pickDate(DateTime? initial) {
    return showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
  }

  String _dateLabel(DateTime? dt) {
    if (dt == null) return 'Tidak dibatasi';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    final repo = ref.read(voucherRepositoryProvider);
    final existing = await repo.getByKode(_kode.text.trim());
    if (existing != null && existing.voucher.id != widget.voucherId) {
      _fail('Kode voucher sudah dipakai.');
      return;
    }

    final input = int.tryParse(_nilai.text.trim()) ?? 0;
    final nilai = _tipe == 'persen' ? input * 100 : input;
    try {
      await repo.save(
        voucherId: widget.voucherId,
        kode: _kode.text.trim(),
        nama: _nama.text.trim(),
        tipe: _tipe,
        nilai: nilai,
        minBelanja: int.tryParse(_minBelanja.text.trim()) ?? 0,
        maxDiskon: _tipe == 'persen' ? int.tryParse(_maxDiskon.text.trim()) : null,
        kuota: _kuota.text.trim().isEmpty ? null : int.tryParse(_kuota.text.trim()),
        maksPerPelanggan: int.tryParse(_maksPerPelanggan.text.trim()) ?? 1,
        mulaiAt: _mulai?.toUtc().toIso8601String(),
        selesaiAt: _selesai == null
            ? null
            : DateTime(_selesai!.year, _selesai!.month, _selesai!.day, 23, 59, 59)
                .toUtc()
                .toIso8601String(),
        isActive: _isActive,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _fail('Gagal menyimpan voucher: $e');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Voucher' : 'Tambah Voucher')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextFormField(
                    controller: _kode,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(labelText: 'Kode', border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Kode wajib diisi.' : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nama,
                    decoration: const InputDecoration(labelText: 'Nama', border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama wajib diisi.' : null,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: _tipe,
                    decoration: const InputDecoration(labelText: 'Tipe', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(value: 'nominal', child: Text('Nominal (Rp)')),
                      DropdownMenuItem(value: 'persen', child: Text('Persen (%)')),
                    ],
                    onChanged: (v) => setState(() => _tipe = v ?? 'nominal'),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nilai,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      labelText: _tipe == 'persen' ? 'Nilai (%)' : 'Nilai (Rp)',
                      helperText: _tipe == 'persen'
                          ? 'contoh 10 = 10%'
                          : formatRupiah(int.tryParse(_nilai.text) ?? 0),
                      border: const OutlineInputBorder(),
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      if (n == null || n <= 0) return 'Nilai harus > 0.';
                      if (_tipe == 'persen' && n > 100) return 'Maksimal 100%.';
                      return null;
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _minBelanja,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Minimal belanja (Rp)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (_tipe == 'persen') ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _maxDiskon,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Maksimal diskon (Rp, opsional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _kuota,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(
                            labelText: 'Kuota (kosong = unlimited)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _maksPerPelanggan,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(
                            labelText: 'Maks / pelanggan',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mulai berlaku'),
                    subtitle: Text(_dateLabel(_mulai)),
                    trailing: IconButton(
                      icon: const Icon(CupertinoIcons.calendar),
                      onPressed: () async {
                        final picked = await _pickDate(_mulai);
                        if (picked != null) setState(() => _mulai = picked);
                      },
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Berakhir'),
                    subtitle: Text(_dateLabel(_selesai)),
                    trailing: IconButton(
                      icon: const Icon(CupertinoIcons.calendar),
                      onPressed: () async {
                        final picked = await _pickDate(_selesai);
                        if (picked != null) setState(() => _selesai = picked);
                      },
                    ),
                  ),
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
}
