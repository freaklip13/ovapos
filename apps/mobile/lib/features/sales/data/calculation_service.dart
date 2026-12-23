import '../../../core/settings/settings_keys.dart';
import '../state/cart_state.dart';

class TaxConfig {
  const TaxConfig({this.enabled = false, this.persen = 0, this.tipe = 'exclusive'});

  final bool enabled;
  final int persen;
  final String tipe;
}

class ServiceChargeConfig {
  const ServiceChargeConfig({this.enabled = false, this.persen = 0});

  final bool enabled;
  final int persen;
}

class RoundingConfig {
  const RoundingConfig({this.mode = 'none'});

  final String mode;
}

class CalculationConfig {
  const CalculationConfig({
    this.tax = const TaxConfig(),
    this.service = const ServiceChargeConfig(),
    this.rounding = const RoundingConfig(),
    this.taxBaseIncludeService = true,
    this.discountLimitPersen = 0,
    this.discountLimitNominal = 0,
  });

  final TaxConfig tax;
  final ServiceChargeConfig service;
  final RoundingConfig rounding;
  final bool taxBaseIncludeService;
  final int discountLimitPersen;
  final int discountLimitNominal;

  factory CalculationConfig.fromSettings(Map<String, String> settings) {
    final servicePersen = int.tryParse(settings[SettingsKeys.serviceChargePersen] ?? '') ?? 0;
    return CalculationConfig(
      tax: TaxConfig(
        enabled: settings[SettingsKeys.taxEnabled] != 'false',
        persen: int.tryParse(settings[SettingsKeys.taxPersen] ?? '') ?? 1100,
        tipe: settings[SettingsKeys.taxTipe] ?? 'exclusive',
      ),
      service: ServiceChargeConfig(enabled: servicePersen > 0, persen: servicePersen),
      rounding: RoundingConfig(mode: settings[SettingsKeys.roundingMode] ?? 'none'),
      taxBaseIncludeService: settings[SettingsKeys.taxBaseIncludeService] != 'false',
      discountLimitPersen: int.tryParse(settings[SettingsKeys.discountLimitPersen] ?? '') ?? 0,
      discountLimitNominal: int.tryParse(settings[SettingsKeys.discountLimitNominal] ?? '') ?? 0,
    );
  }

  bool exceedsDiscountLimit({required int persen, required int nominal}) {
    if (persen == 0 && nominal == 0) {
      return false;
    }
    if (discountLimitPersen == 0 && discountLimitNominal == 0) {
      return true;
    }
    if (discountLimitPersen > 0 && persen > discountLimitPersen) {
      return true;
    }
    if (discountLimitNominal > 0 && nominal > discountLimitNominal) {
      return true;
    }
    return false;
  }
}

class DiskonComponent {
  const DiskonComponent({required this.tipe, required this.label, required this.nominal});

  final String tipe;
  final String label;
  final int nominal;

  Map<String, Object> toJson() => {'tipe': tipe, 'label': label, 'nominal': nominal};
}

class CalculationResult {
  const CalculationResult({
    required this.subtotal,
    required this.diskonItemTotal,
    required this.afterItemDiscount,
    required this.diskonTransaksiManual,
    required this.afterDiskonTransaksi,
    required this.voucherDiscount,
    required this.afterVoucher,
    required this.memberDiscount,
    required this.afterAllDiscounts,
    required this.serviceCharge,
    required this.taxBase,
    required this.pajak,
    required this.totalBeforeRounding,
    required this.pembulatan,
    required this.total,
    required this.components,
  });

  final int subtotal;
  final int diskonItemTotal;
  final int afterItemDiscount;
  final int diskonTransaksiManual;
  final int afterDiskonTransaksi;
  final int voucherDiscount;
  final int afterVoucher;
  final int memberDiscount;
  final int afterAllDiscounts;
  final int serviceCharge;
  final int taxBase;
  final int pajak;
  final int totalBeforeRounding;
  final int pembulatan;
  final int total;
  final List<DiskonComponent> components;
}

/// Pure function integer Rupiah. Urutan: item → transaksi → voucher → member
/// → service → pajak → pembulatan (docs/06).
class CalculationService {
  const CalculationService();

  CalculationResult compute({
    required List<CartItem> items,
    required CalculationConfig config,
    int diskonManualPersen = 0,
    int diskonManualNominal = 0,
    int voucherNominal = 0,
    int memberDiskonPersen = 0,
  }) {
    final subtotal = items.fold(0, (sum, item) => sum + item.hargaJual * item.qty);
    const diskonItemTotal = 0; // Diskon per item: M3.
    final afterItem = subtotal - diskonItemTotal;

    final manual = diskonManualPersen > 0
        ? _min(afterItem * diskonManualPersen ~/ 10000, afterItem)
        : _min(diskonManualNominal, afterItem);
    var cappedManual = manual;
    if (config.discountLimitPersen > 0) {
      final cap = afterItem * config.discountLimitPersen ~/ 10000;
      if (cappedManual > cap) {
        cappedManual = cap;
      }
    }
    if (config.discountLimitNominal > 0 && cappedManual > config.discountLimitNominal) {
      cappedManual = config.discountLimitNominal;
    }
    final afterManual = afterItem - cappedManual;

    final voucher = _min(voucherNominal, afterManual);
    final afterVoucher = afterManual - voucher;

    final member = afterVoucher * memberDiskonPersen ~/ 10000;
    final afterAll = afterVoucher - member;

    final service = config.service.enabled ? afterAll * config.service.persen ~/ 10000 : 0;

    var pajak = 0;
    var taxBase = afterAll;
    var totalBeforeRounding = afterAll + service;

    if (config.tax.enabled) {
      if (config.tax.tipe == 'inclusive') {
        pajak = afterAll * config.tax.persen ~/ (10000 + config.tax.persen);
        taxBase = afterAll - pajak;
      } else {
        taxBase = config.taxBaseIncludeService ? afterAll + service : afterAll;
        pajak = taxBase * config.tax.persen ~/ 10000;
        totalBeforeRounding = afterAll + service + pajak;
      }
    }

    final total = _round(totalBeforeRounding, config.rounding.mode);
    final pembulatan = total - totalBeforeRounding;

    final components = <DiskonComponent>[
      if (manual > 0) DiskonComponent(tipe: 'transaksi', label: 'Diskon transaksi', nominal: cappedManual),
      if (voucher > 0) DiskonComponent(tipe: 'voucher', label: 'Voucher', nominal: voucher),
      if (member > 0) DiskonComponent(tipe: 'member', label: 'Member', nominal: member),
    ];

    return CalculationResult(
      subtotal: subtotal,
      diskonItemTotal: diskonItemTotal,
      afterItemDiscount: afterItem,
      diskonTransaksiManual: cappedManual,
      afterDiskonTransaksi: afterManual,
      voucherDiscount: voucher,
      afterVoucher: afterVoucher,
      memberDiscount: member,
      afterAllDiscounts: afterAll,
      serviceCharge: service,
      taxBase: taxBase,
      pajak: pajak,
      totalBeforeRounding: totalBeforeRounding,
      pembulatan: pembulatan,
      total: total,
      components: components,
    );
  }

  int _round(int value, String mode) {
    switch (mode) {
      case 'up_100':
        return ((value + 99) ~/ 100) * 100;
      case 'down_100':
        return (value ~/ 100) * 100;
      case 'nearest_100':
        return ((value + 50) ~/ 100) * 100;
      default:
        return value;
    }
  }

  int _min(int a, int b) => a < b ? a : b;
}
