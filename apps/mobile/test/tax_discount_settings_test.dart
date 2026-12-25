import 'dart:convert';

import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/settings/settings_keys.dart';
import 'package:ovapos/features/settings/data/settings_repository.dart';
import 'package:ovapos/features/settings/data/tax_discount_settings_service.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late TaxDiscountSettingsService service;

  setUp(() async {
    db = createInMemoryDb();
    settings = SettingsRepository(db);
    service = TaxDiscountSettingsService(db, settings);

    await db.into(db.roles).insert(RolesCompanion.insert(nama: 'manager'));
    final role = await db.select(db.roles).getSingle();
    await db.into(db.users).insert(
          UsersCompanion.insert(
            id: const Value('u1'),
            nama: 'Manager',
            username: 'manager',
            pinHash: 'hash',
            roleId: role.id,
          ),
        );
  });

  tearDown(() => db.close());

  Future<void> saveAll({
    bool taxEnabled = true,
    int taxPersenBp = 1100,
    String taxTipe = 'exclusive',
    bool taxBaseIncludeService = true,
    int discountLimitPersenBp = 0,
    int discountLimitNominal = 0,
  }) {
    return service.save(
      taxEnabled: taxEnabled,
      taxPersenBp: taxPersenBp,
      taxTipe: taxTipe,
      taxBaseIncludeService: taxBaseIncludeService,
      discountLimitPersenBp: discountLimitPersenBp,
      discountLimitNominal: discountLimitNominal,
      userId: 'u1',
    );
  }

  test('simpan pajak persen 11% menjadi basis point 1100', () async {
    await saveAll(taxPersenBp: 1100);
    expect(await settings.get(SettingsKeys.taxPersen), '1100');
    expect((await settings.getAll())[SettingsKeys.taxPersen], '1100');
  });

  test('simpan tipe pajak inclusive', () async {
    await saveAll(taxTipe: 'inclusive');
    expect(await settings.get(SettingsKeys.taxTipe), 'inclusive');
  });

  test('simpan limit diskon persen 10% menjadi 1000', () async {
    await saveAll(discountLimitPersenBp: 1000);
    expect(await settings.get(SettingsKeys.discountLimitPersen), '1000');
  });

  test('simpan limit diskon nominal 50000', () async {
    await saveAll(discountLimitNominal: 50000);
    expect(await settings.get(SettingsKeys.discountLimitNominal), '50000');
  });

  test('audit log settings.update tercatat dengan data sebelum/sesudah', () async {
    await saveAll(
      taxEnabled: false,
      taxPersenBp: 1200,
      taxTipe: 'inclusive',
      taxBaseIncludeService: false,
      discountLimitPersenBp: 1500,
      discountLimitNominal: 25000,
    );

    final logs = await db.select(db.auditLogs).get();
    expect(logs.length, 1);
    final log = logs.single;
    expect(log.aksi, 'settings.update');
    expect(log.entitas, 'settings');
    expect(log.entitasId, 'tax_discount');
    expect(log.reason, 'Ubah pengaturan pajak/diskon');
    expect(log.userId, 'u1');
    expect(log.perangkat, 'app');

    final before = jsonDecode(log.dataSebelum!) as Map<String, dynamic>;
    final after = jsonDecode(log.dataSesudah!) as Map<String, dynamic>;
    expect(before[SettingsKeys.taxPersen], '1100');
    expect(after[SettingsKeys.taxPersen], '1200');
    expect(after[SettingsKeys.taxTipe], 'inclusive');
    expect(after[SettingsKeys.taxEnabled], 'false');
    expect(after[SettingsKeys.discountLimitNominal], '25000');
  });

  test('parse persen menerima koma dan menolak format tidak valid', () {
    expect(parsePercentToBasisPoint('11'), 1100);
    expect(parsePercentToBasisPoint('11,5'), 1150);
    expect(parsePercentToBasisPoint('0'), 0);
    expect(parsePercentToBasisPoint('abc'), isNull);
    expect(parsePercentToBasisPoint(''), isNull);
    expect(percentFromBasisPoint(1100), '11');
    expect(percentFromBasisPoint(1150), '11.5');
  });
}
