import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/approval_dialog.dart';
import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/shift_repository.dart';

class CashMovementPage extends ConsumerStatefulWidget {
  const CashMovementPage({super.key});

  @override
  ConsumerState<CashMovementPage> createState() => _CashMovementPageState();
}

class _CashMovementPageState extends ConsumerState<CashMovementPage> {
  final _jumlah = TextEditingController();
  final _catatan = TextEditingController();

  String _tipe = 'masuk';
  String _kategori = 'tambah_modal';
  Shift? _shift;
  int _kasSistem = 0;
  bool _loading = true;
  bool _saving = false;

  static const Map<String, List<String>> _kategoriOptions = {
    'masuk': ['tambah_modal', 'pengembalian_kas', 'lain_lain'],
    'keluar': ['ambil_setoran', 'belanja_operasional', 'kasbon', 'lain_lain'],
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _jumlah.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(shiftRepositoryProvider);
    final shift = await repo.findActiveByDevice();
    final sistem = shift == null ? 0 : await repo.computeKasSistem(shift.id);
    if (!mounted) return;
    setState(() {
      _shift = shift;
      _kasSistem = sistem;
      _loading = false;
    });
  }

  Future<void> _submit() async {
    final shift = _shift;
    final user = ref.read(sessionProvider).user;
    if (shift == null || user == null) return;
    final jumlah = int.tryParse(_jumlah.text.trim()) ?? 0;
    if (jumlah <= 0) return;

    final role = ref.read(sessionProvider).roleName;
    var approved = role == 'manager' || role == 'owner';
    final needsApproval =
        !approved || (_tipe == 'keluar' && jumlah > _kasSistem);
    if (needsApproval) {
      final approver = await requestManagerApproval(context, ref, action: 'Cash $_tipe');
      if (approver == null) return;
      approved = true;
    }

    final dbTipe = _tipe == 'keluar' && _kategori == 'ambil_setoran' ? 'setor' : _tipe;
    setState(() => _saving = true);
    try {
      await ref.read(shiftRepositoryProvider).recordCashMovement(
            shiftId: shift.id,
            tipe: dbTipe,
            kategori: _kategori,
            jumlah: jumlah,
            catatan: _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
            userId: user.id,
            approved: approved,
          );
      if (mounted) Navigator.pop(context, true);
    } on ShiftException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_shift == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Cash In/Out')),
        body: const Center(child: Text('Tidak ada shift aktif.')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Cash In/Out')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Kas sistem: ${formatRupiah(_kasSistem)}'),
          const SizedBox(height: 8),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'masuk', label: Text('Masuk'), icon: Icon(CupertinoIcons.add)),
              ButtonSegment(value: 'keluar', label: Text('Keluar'), icon: Icon(CupertinoIcons.minus)),
            ],
            selected: {_tipe},
            onSelectionChanged: (value) => setState(() {
              _tipe = value.first;
              _kategori = _kategoriOptions[_tipe]!.first;
            }),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            value: _kategori,
            decoration: const InputDecoration(labelText: 'Kategori', border: OutlineInputBorder()),
            items: [
              for (final kategori in _kategoriOptions[_tipe]!)
                DropdownMenuItem(value: kategori, child: Text(kategori)),
            ],
            onChanged: (value) => setState(() => _kategori = value ?? _kategoriOptions[_tipe]!.first),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _jumlah,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Jumlah', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _catatan,
            decoration: const InputDecoration(labelText: 'Catatan', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Simpan'),
            ),
          ),
        ],
      ),
    );
  }
}
