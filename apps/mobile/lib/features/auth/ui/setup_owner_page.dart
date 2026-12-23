import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../state/session_notifier.dart';
import 'pin_field.dart';

/// Wizard pertama kali: buat akun owner. Tidak ada kredensial default.
class SetupOwnerPage extends ConsumerStatefulWidget {
  const SetupOwnerPage({super.key});

  @override
  ConsumerState<SetupOwnerPage> createState() => _SetupOwnerPageState();
}

class _SetupOwnerPageState extends ConsumerState<SetupOwnerPage> {
  final _formKey = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _username = TextEditingController();
  final _pin = TextEditingController();
  final _pinConfirm = TextEditingController();
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _nama.dispose();
    _username.dispose();
    _pin.dispose();
    _pinConfirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    if (_pin.text.length != 6) {
      setState(() => _error = 'PIN harus 6 digit angka.');
      return;
    }
    if (_pin.text != _pinConfirm.text) {
      setState(() => _error = 'Konfirmasi PIN tidak cocok.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });

    final auth = ref.read(authRepositoryProvider);
    final roleId = await auth.roleIdByName('owner');
    if (roleId == null) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Role owner belum tersedia. Jalankan seed terlebih dahulu.';
        });
      }
      return;
    }

    try {
      await auth.createUser(
        nama: _nama.text.trim(),
        username: _username.text.trim(),
        pin: _pin.text,
        roleId: roleId,
      );
      ref.read(hasOwnerProvider.notifier).state = true;
      final ok = await ref.read(sessionProvider.notifier).login(_username.text.trim(), _pin.text);
      if (mounted && ok) {
        context.go('/home');
        return;
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Gagal membuat akun owner: $e');
      }
    }

    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Setup Owner', style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 4),
                  const Text('Buat akun owner pertama. Tidak ada PIN default.'),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _nama,
                    decoration: const InputDecoration(labelText: 'Nama', border: OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Nama wajib diisi.' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _username,
                    decoration: const InputDecoration(labelText: 'Username', border: OutlineInputBorder()),
                    validator: (v) =>
                        (v == null || v.trim().length < 3) ? 'Username minimal 3 karakter.' : null,
                  ),
                  const SizedBox(height: 12),
                  PinField(
                    controller: _pin,
                    label: 'PIN (6 digit)',
                  ),
                  const SizedBox(height: 12),
                  PinField(
                    controller: _pinConfirm,
                    label: 'Konfirmasi PIN',
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Buat Akun & Masuk'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
