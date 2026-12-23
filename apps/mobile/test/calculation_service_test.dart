import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/features/sales/data/calculation_service.dart';
import 'package:ovapos/features/sales/state/cart_state.dart';

void main() {
  const service = CalculationService();

  CartItem item(int harga, {int qty = 1}) => CartItem(
        productId: 'p',
        namaSnapshot: 'Produk',
        hargaJual: harga,
        hargaModal: 0,
        qty: qty,
      );

  const taxExclusive = CalculationConfig(tax: TaxConfig(enabled: true, persen: 1100));
  const taxInclusive = CalculationConfig(tax: TaxConfig(enabled: true, persen: 1100, tipe: 'inclusive'));

  test('kasus 1: sederhana + PPN exclusive', () {
    final r = service.compute(items: [item(18000, qty: 2)], config: taxExclusive);
    expect(r.subtotal, 36000);
    expect(r.pajak, 3960);
    expect(r.total, 39960);
    expect(r.pembulatan, 0);
  });

  test('kasus 2: member 10% + PPN 11% + up_100', () {
    final r = service.compute(
      items: [item(58000)],
      config: const CalculationConfig(
        tax: TaxConfig(enabled: true, persen: 1100),
        rounding: RoundingConfig(mode: 'up_100'),
      ),
      memberDiskonPersen: 1000,
    );
    expect(r.memberDiscount, 5800);
    expect(r.afterAllDiscounts, 52200);
    expect(r.pajak, 5742);
    expect(r.total, 58000);
    expect(r.pembulatan, 58);
  });

  test('kasus 3: voucher 15.000 + PPN + up_100', () {
    final r = service.compute(
      items: [item(62000)],
      config: const CalculationConfig(
        tax: TaxConfig(enabled: true, persen: 1100),
        rounding: RoundingConfig(mode: 'up_100'),
      ),
      voucherNominal: 15000,
    );
    expect(r.voucherDiscount, 15000);
    expect(r.afterVoucher, 47000);
    expect(r.pajak, 5170);
    expect(r.total, 52200);
    expect(r.pembulatan, 30);
  });

  test('kasus 4: inclusive tax diekstrak, tidak menambah total', () {
    final r = service.compute(items: [item(55500)], config: taxInclusive);
    expect(r.pajak, 5500);
    expect(r.taxBase, 50000);
    expect(r.total, 55500);
  });

  test('kasus 5: service charge masuk tax base', () {
    final r = service.compute(
      items: [item(50000)],
      config: const CalculationConfig(
        tax: TaxConfig(enabled: true, persen: 1100),
        service: ServiceChargeConfig(enabled: true, persen: 500),
      ),
    );
    expect(r.serviceCharge, 2500);
    expect(r.taxBase, 52500);
    expect(r.pajak, 5775);
    expect(r.total, 58275);
  });

  test('kasus 6: diskon persen di-cap ke limit, limit dilaporkan terlampaui', () {
    const config = CalculationConfig(discountLimitPersen: 1000);
    final r = service.compute(
      items: [item(100000)],
      config: config,
      diskonManualPersen: 1500,
    );
    expect(r.diskonTransaksiManual, 10000);
    expect(
      config.exceedsDiscountLimit(persen: 1500, nominal: r.diskonTransaksiManual),
      isTrue,
    );
  });

  test('boundary: subtotal 0', () {
    final r = service.compute(items: const [], config: taxExclusive);
    expect(r.total, 0);
    expect(r.pajak, 0);
  });

  test('diskon melebihi subtotal di-cap ke subtotal', () {
    final r = service.compute(
      items: [item(30000)],
      config: const CalculationConfig(),
      diskonManualNominal: 50000,
    );
    expect(r.diskonTransaksiManual, 30000);
    expect(r.total, 0);
  });

  test('pembulatan nearest_100', () {
    final r = service.compute(
      items: [item(57942)],
      config: const CalculationConfig(rounding: RoundingConfig(mode: 'nearest_100')),
    );
    expect(r.total, 57900);
    expect(r.pembulatan, -42);
  });
}
