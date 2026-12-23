import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/state/session_notifier.dart';
import '../data/shift_repository.dart';

class OpenShiftPage extends ConsumerStatefulWidget {
  const OpenShiftPage({super.key});

  @override
  ConsumerState<OpenShiftPage> createState() => _OpenShiftPageState();
}

class _OpenShiftPageState extends ConsumerState<OpenShiftPage> {
  final _kasAwal = TextEditingController(text: '0');
  final _catatan = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _kasAwal.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final user = ref.read(sessionProvider).user;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(shiftRepositoryProvider).openShift(
            kasirId: user.id,
            kasAwal: int.tryParse(_kasAwal.text.trim()) ?? 0,
            catatan: _catatan.text.trim().isEmpty ? null : _catatan.text.trim(),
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
    final user = ref.watch(sessionProvider.select((s) => s.user));

    return Scaffold(
      appBar: AppBar(title: const Text('Buka Shift')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Kasir'),
            subtitle: Text(user?.nama ?? '-'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _kasAwal,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Kas awal (uang fisik di drawer)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _catatan,
            decoration: const InputDecoration(labelText: 'Catatan (opsional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Buka Shift'),
            ),
          ),
        ],
      ),
    );
  }
}
