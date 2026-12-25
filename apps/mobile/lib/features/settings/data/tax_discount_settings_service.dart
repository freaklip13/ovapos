import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/settings/settings_keys.dart';
import 'settings_repository.dart';

/// Simpan pengaturan pajak & diskon beserta audit log dalam satu transaksi DB.
class TaxDiscountSettingsService {
  TaxDiscountSettingsService(this._db, this._settings);

  final AppDatabase _db;
  final SettingsRepository _settings;

  Future<void> save({
    required bool taxEnabled,
    required int taxPersenBp,
    required String taxTipe,
    required bool taxBaseIncludeService,
    required int discountLimitPersenBp,
    required int discountLimitNominal,
    String? userId,
  }) async {
    if (taxPersenBp < 0 || taxPersenBp > 10000) {
      throw ArgumentError('Persen pajak harus 0–100%.');
    }
    if (taxTipe != 'exclusive' && taxTipe != 'inclusive') {
      throw ArgumentError('Tipe pajak harus exclusive atau inclusive.');
    }
    if (discountLimitPersenBp < 0 || discountLimitPersenBp > 10000) {
      throw ArgumentError('Limit diskon persen harus 0–100%.');
    }
    if (discountLimitNominal < 0) {
      throw ArgumentError('Limit diskon nominal tidak boleh negatif.');
    }

    final before = _snapshot(await _settings.getAll());
    final after = <String, String>{
      SettingsKeys.taxEnabled: '$taxEnabled',
      SettingsKeys.taxPersen: '$taxPersenBp',
      SettingsKeys.taxTipe: taxTipe,
      SettingsKeys.taxBaseIncludeService: '$taxBaseIncludeService',
      SettingsKeys.discountLimitPersen: '$discountLimitPersenBp',
      SettingsKeys.discountLimitNominal: '$discountLimitNominal',
    };

    await _db.transaction(() async {
      await _settings.set(SettingsKeys.taxEnabled, after[SettingsKeys.taxEnabled]!);
      await _settings.set(SettingsKeys.taxPersen, after[SettingsKeys.taxPersen]!);
      await _settings.set(SettingsKeys.taxTipe, after[SettingsKeys.taxTipe]!);
      await _settings.set(
        SettingsKeys.taxBaseIncludeService,
        after[SettingsKeys.taxBaseIncludeService]!,
      );
      await _settings.set(
        SettingsKeys.discountLimitPersen,
        after[SettingsKeys.discountLimitPersen]!,
      );
      await _settings.set(
        SettingsKeys.discountLimitNominal,
        after[SettingsKeys.discountLimitNominal]!,
      );

      await _db.into(_db.auditLogs).insert(
            AuditLogsCompanion.insert(
              userId: Value(userId),
              aksi: 'settings.update',
              entitas: 'settings',
              entitasId: 'tax_discount',
              dataSebelum: Value(jsonEncode(before)),
              dataSesudah: Value(jsonEncode(after)),
              reason: const Value('Ubah pengaturan pajak/diskon'),
              perangkat: 'app',
              createdAt: Value(DateTime.now().toUtc().toIso8601String()),
            ),
          );
    });
  }

  Map<String, String> _snapshot(Map<String, String> all) => {
        SettingsKeys.taxEnabled: all[SettingsKeys.taxEnabled] ?? 'true',
        SettingsKeys.taxPersen: all[SettingsKeys.taxPersen] ?? '1100',
        SettingsKeys.taxTipe: all[SettingsKeys.taxTipe] ?? 'exclusive',
        SettingsKeys.taxBaseIncludeService:
            all[SettingsKeys.taxBaseIncludeService] ?? 'true',
        SettingsKeys.discountLimitPersen: all[SettingsKeys.discountLimitPersen] ?? '0',
        SettingsKeys.discountLimitNominal: all[SettingsKeys.discountLimitNominal] ?? '0',
      };
}

/// Konversi basis point (1100 = 11%) ke teks persen untuk form.
String percentFromBasisPoint(int basisPoint) {
  if (basisPoint % 100 == 0) {
    return '${basisPoint ~/ 100}';
  }
  final whole = basisPoint ~/ 100;
  final fraction = (basisPoint % 100).toString().padLeft(2, '0').replaceFirst(RegExp(r'0+$'), '');
  return '$whole.$fraction';
}

/// Konversi input persen pengguna ("11" / "11,5") ke basis point.
/// Mengembalikan null bila format tidak valid.
int? parsePercentToBasisPoint(String raw) {
  final normalized = raw.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(normalized)) {
    return null;
  }
  final parts = normalized.split('.');
  final whole = int.tryParse(parts[0]);
  if (whole == null) {
    return null;
  }
  final fraction = parts.length == 1 ? '00' : parts[1].padRight(2, '0');
  return whole * 100 + int.parse(fraction);
}
