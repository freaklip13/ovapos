import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/utils/id.dart';

class VoucherDetail {
  const VoucherDetail({required this.voucher, required this.discount});

  final Voucher voucher;
  final Discount discount;
}

class VoucherValidation {
  const VoucherValidation({required this.isValid, this.error, this.detail, this.diskonNominal = 0});

  final bool isValid;
  final String? error;
  final VoucherDetail? detail;
  final int diskonNominal;
}

class VoucherRepository {
  VoucherRepository(this._db);

  final AppDatabase _db;

  Future<List<VoucherDetail>> list({bool activeOnly = true}) async {
    final query = _db.select(_db.vouchers).join([
      innerJoin(_db.discounts, _db.discounts.id.equalsExp(_db.vouchers.discountId)),
    ]);
    if (activeOnly) {
      query.where(_db.vouchers.isActive.equals(true));
    }
    final rows = await query.get();
    return [
      for (final row in rows)
        VoucherDetail(
          voucher: row.readTable(_db.vouchers),
          discount: row.readTable(_db.discounts),
        ),
    ];
  }

  Future<VoucherDetail?> getByKode(String kode) async {
    final target = kode.trim().toLowerCase();
    final rows = await list(activeOnly: false);
    for (final row in rows) {
      if (row.voucher.kode.toLowerCase() == target) {
        return row;
      }
    }
    return null;
  }

  Future<VoucherDetail?> getById(String id) async {
    final rows = await list(activeOnly: false);
    for (final row in rows) {
      if (row.voucher.id == id) {
        return row;
      }
    }
    return null;
  }

  Future<VoucherValidation> validate(
    String kode,
    int subtotal, {
    String? pelangganId,
  }) async {
    final detail = await getByKode(kode);
    if (detail == null) {
      return const VoucherValidation(isValid: false, error: 'Voucher tidak ditemukan.');
    }

    final voucher = detail.voucher;
    final discount = detail.discount;
    final now = DateTime.now().toUtc();

    if (!voucher.isActive) {
      return const VoucherValidation(isValid: false, error: 'Voucher tidak aktif.');
    }
    final mulai = voucher.mulaiAt == null ? null : DateTime.tryParse(voucher.mulaiAt!)?.toUtc();
    if (mulai != null && now.isBefore(mulai)) {
      return const VoucherValidation(isValid: false, error: 'Voucher belum berlaku.');
    }
    final selesai = voucher.selesaiAt == null ? null : DateTime.tryParse(voucher.selesaiAt!)?.toUtc();
    if (selesai != null && now.isAfter(selesai)) {
      return const VoucherValidation(isValid: false, error: 'Voucher sudah kadaluarsa.');
    }
    if (voucher.kuota != null && voucher.terpakai >= voucher.kuota!) {
      return const VoucherValidation(isValid: false, error: 'Kuota voucher habis.');
    }
    if (subtotal < discount.minBelanja) {
      return VoucherValidation(
        isValid: false,
        error: 'Minimal belanja Rp ${discount.minBelanja}.',
      );
    }

    var nominal = discount.tipe == 'persen'
        ? subtotal * discount.nilai ~/ 10000
        : discount.nilai;
    if (discount.tipe == 'persen' && discount.maxDiskon != null) {
      nominal = nominal < discount.maxDiskon! ? nominal : discount.maxDiskon!;
    }
    nominal = nominal < subtotal ? nominal : subtotal;

    return VoucherValidation(
      isValid: true,
      detail: detail,
      diskonNominal: nominal,
    );
  }

  Future<String> save({
    String? voucherId,
    required String kode,
    required String nama,
    required String tipe,
    required int nilai,
    int minBelanja = 0,
    int? maxDiskon,
    int? kuota,
    int maksPerPelanggan = 1,
    String? mulaiAt,
    String? selesaiAt,
    bool isActive = true,
  }) async {
    return _db.transaction(() async {
      final normalizedKode = kode.trim().toUpperCase();
      if (voucherId == null) {
        final discountId = newId();
        await _db.into(_db.discounts).insert(
              DiscountsCompanion.insert(
                id: Value(discountId),
                nama: nama,
                tipe: tipe,
                nilai: nilai,
                minBelanja: Value(minBelanja),
                maxDiskon: Value(maxDiskon),
                isActive: Value(isActive),
              ),
            );
        final newVoucherId = newId();
        await _db.into(_db.vouchers).insert(
              VouchersCompanion.insert(
                id: Value(newVoucherId),
                kode: normalizedKode,
                discountId: discountId,
                kuota: Value(kuota),
                maksPerPelanggan: Value(maksPerPelanggan),
                mulaiAt: Value(mulaiAt),
                selesaiAt: Value(selesaiAt),
                isActive: Value(isActive),
              ),
            );
        return newVoucherId;
      }

      final existing = await (_db.select(_db.vouchers)..where((t) => t.id.equals(voucherId))).getSingle();
      await (_db.update(_db.discounts)..where((t) => t.id.equals(existing.discountId))).write(
        DiscountsCompanion(
          nama: Value(nama),
          tipe: Value(tipe),
          nilai: Value(nilai),
          minBelanja: Value(minBelanja),
          maxDiskon: Value(maxDiskon),
          isActive: Value(isActive),
          updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
        ),
      );
      await (_db.update(_db.vouchers)..where((t) => t.id.equals(voucherId))).write(
        VouchersCompanion(
          kode: Value(normalizedKode),
          kuota: Value(kuota),
          maksPerPelanggan: Value(maksPerPelanggan),
          mulaiAt: Value(mulaiAt),
          selesaiAt: Value(selesaiAt),
          isActive: Value(isActive),
          updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
        ),
      );
      return voucherId;
    });
  }

  Future<void> deactivate(String id) async {
    await (_db.update(_db.vouchers)..where((t) => t.id.equals(id))).write(
      VouchersCompanion(isActive: const Value(false), updatedAt: Value(DateTime.now().toUtc().toIso8601String())),
    );
  }

  Future<void> incrementTerpakai(String id) async {
    final row = await (_db.select(_db.vouchers)..where((t) => t.id.equals(id))).getSingle();
    await (_db.update(_db.vouchers)..where((t) => t.id.equals(id))).write(
      VouchersCompanion(terpakai: Value(row.terpakai + 1)),
    );
  }
}
