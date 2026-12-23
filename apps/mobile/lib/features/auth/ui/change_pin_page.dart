import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/data/pin_service.dart';
import '../../auth/state/session_notifier.dart';
import '../../auth/ui/pin_field.dart';

class ChangePinPage extends ConsumerStatefulWidget {
  const ChangePinPage({super.key});

  @override
  ConsumerState<ChangePinPage> createState() => _ChangePinPageState();
}

class _ChangePinPageState extends ConsumerState<ChangePinPage> {
  final _current = TextEditingController();
  final _newPin = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _newPin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final user = ref.read(sessionProvider).user;
    if (user == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(pinServiceProvider).changeOwnPin(
            userId: user.id,
            currentPin: _current.text,
            newPin: _newPin.text,
            confirmPin: _confirm.text,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN berhasil diubah.')));
      Navigator.pop(context, true);
    } on PinException catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Gagal mengubah PIN: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ubah PIN')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PinField(controller: _current, label: 'PIN saat ini'),
          const SizedBox(height: 12),
          PinField(controller: _newPin, label: 'PIN baru (6 digit)'),
          const SizedBox(height: 12),
          PinField(controller: _confirm, label: 'Konfirmasi PIN baru'),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Ubah PIN'),
            ),
          ),
        ],
      ),
    );
  }
}
