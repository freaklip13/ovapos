import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/features/vouchers/data/voucher_repository.dart';

import 'helpers/db_helper.dart';

void main() {
  late AppDatabase db;
  late VoucherRepository repo;

  setUp(() {
    db = createInMemoryDb();
    repo = VoucherRepository(db);
  });

  tearDown(() => db.close());

  Future<String> createVoucher({
    int? kuota,
    int minBelanja = 0,
    String? selesaiAt,
  }) {
    return repo.save(
      kode: 'HEMAT',
      nama: 'Hemat 5rb',
      tipe: 'nominal',
      nilai: 5000,
      kuota: kuota,
      minBelanja: minBelanja,
      selesaiAt: selesaiAt,
    );
  }

  test('validate voucher aktif mengembalikan diskon', () async {
    await createVoucher();
    final result = await repo.validate('hemat', 20000);
    expect(result.isValid, isTrue);
    expect(result.diskonNominal, 5000);
  });

  test('voucher kadaluarsa ditolak', () async {
    await createVoucher(selesaiAt: DateTime.utc(2020).toIso8601String());
    final result = await repo.validate('HEMAT', 20000);
    expect(result.isValid, isFalse);
    expect(result.error, 'Voucher sudah kadaluarsa.');
  });

  test('kuota habis ditolak', () async {
    final id = await createVoucher(kuota: 1);
    await repo.incrementTerpakai(id);
    final result = await repo.validate('HEMAT', 20000);
    expect(result.isValid, isFalse);
    expect(result.error, 'Kuota voucher habis.');
  });

  test('min belanja tidak terpenuhi ditolak', () async {
    await createVoucher(minBelanja: 50000);
    final result = await repo.validate('HEMAT', 20000);
    expect(result.isValid, isFalse);
    expect(result.error, contains('Minimal belanja'));
  });

  test('incrementTerpakai menaikkan counter', () async {
    final id = await createVoucher();
    await repo.incrementTerpakai(id);
    final detail = await repo.getByKode('HEMAT');
    expect(detail?.voucher.terpakai, 1);
  });
}
