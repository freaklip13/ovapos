import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/approval_dialog.dart';
import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/shift_repository.dart';

class CloseShiftPage extends ConsumerStatefulWidget {
  const CloseShiftPage({super.key});

  @override
  ConsumerState<CloseShiftPage> createState() => _CloseShiftPageState();
}

class _CloseShiftPageState extends ConsumerState<CloseShiftPage> {
  final _kasFisik = TextEditingController();
  final _catatan = TextEditingController();

  Shift? _shift;
  int _kasSistem = 0;
  int _threshold = 50000;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _kasFisik.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _kasFisik.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(shiftRepositoryProvider);
    final shift = await repo.findActiveByDevice();
    final sistem = shift == null ? 0 : await repo.computeKasSistem(shift.id);
    final thresholdRaw = await ref.read(settingsRepositoryProvider).get('shift.selisih_threshold');
    if (!mounted) return;
    setState(() {
      _shift = shift;
      _kasSistem = sistem;
      _threshold = int.tryParse(thresholdRaw ?? '') ?? 50000;
      _loading = false;
    });
  }

  int get _kasFisikValue => int.tryParse(_kasFisik.text.trim()) ?? 0;
  int get _selisih => _kasFisikValue - _kasSistem;
  bool get _needsApproval => _selisih < 0 || _selisih.abs() > _threshold;

  Future<void> _submit() async {
    final shift = _shift;
    if (shift == null) return;
    if (_selisih != 0 && _catatan.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan wajib (10–200 karakter) bila ada selisih.')),
      );
      return;
    }

    final role = ref.read(sessionProvider).roleName;
    var approved = role == 'manager' || role == 'owner';
    if (_needsApproval && !approved) {
      final approver = await requestManagerApproval(context, ref, action: 'Tutup shift dengan selisih');
      if (approver == null) return;
      approved = true;
    }

    setState(() => _saving = true);
    try {
      await ref.read(shiftRepositoryProvider).closeShift(
            shiftId: shift.id,
            kasAkhir: _kasFisikValue,
            catatan: _catatan.text.trim(),
            approved: approved,
            selisihThreshold: _threshold,
          );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Shift ditutup'),
          content: const Text('Rekap shift dapat dicetak.'),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                final result = await ref.read(printServiceProvider).printRekapShift(shift.id);
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      result.success ? 'Rekap terkirim ke printer.' : 'Cetak rekap gagal: ${result.error ?? '-'}',
                    ),
                  ),
                );
              },
              child: const Text('Cetak Rekap'),
            ),
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Tutup')),
          ],
        ),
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
        appBar: AppBar(title: const Text('Tutup Shift')),
        body: const Center(child: Text('Tidak ada shift aktif.')),
      );
    }

    final canSubmit = !_saving && (_selisih == 0 || _catatan.text.trim().length >= 10);

    return Scaffold(
      appBar: AppBar(title: const Text('Tutup Shift')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _row('Kas awal', formatRupiah(_shift!.kasAwal)),
          _row('Kas sistem', formatRupiah(_kasSistem)),
          const Divider(height: 24),
          TextField(
            controller: _kasFisik,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Kas fisik di drawer',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Selisih: ${formatRupiah(_selisih)}',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: _selisih == 0 ? Colors.green : Colors.red,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _catatan,
            maxLength: 200,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Catatan',
              helperText: 'Wajib (10–200 karakter) bila ada selisih',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: canSubmit ? _submit : null,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Tutup Shift'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value),
        ],
      ),
    );
  }
}
