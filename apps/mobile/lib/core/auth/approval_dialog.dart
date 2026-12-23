import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../core/di/providers.dart';

/// Minta approval manager/owner dengan username + PIN.
/// Return user approver, atau null bila dibatalkan/gagal.
Future<User?> requestManagerApproval(
  BuildContext context,
  WidgetRef ref, {
  required String action,
}) async {
  final username = TextEditingController();
  final pin = TextEditingController();

  try {
    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approval Manager'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Aksi: $action'),
            const SizedBox(height: 12),
            TextField(
              controller: username,
              decoration: const InputDecoration(labelText: 'Username manager', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'PIN', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Setujui')),
        ],
      ),
    );
    if (submitted != true) {
      return null;
    }

    final user = await ref.read(authRepositoryProvider).authenticate(username.text.trim(), pin.text);
    if (user == null) {
      return null;
    }
    final role = await ref.read(authRepositoryProvider).roleNameById(user.roleId);
    if (role != 'manager' && role != 'owner') {
      return null;
    }
    return user;
  } finally {
    username.dispose();
    pin.dispose();
  }
}
