/// Kunci setting yang dipakai lintas fitur (hindari typo).
abstract final class SettingsKeys {
  static const taxEnabled = 'tax.enabled';
  static const taxPersen = 'taxes.persen';
  static const taxTipe = 'taxes.tipe';
  static const serviceChargePersen = 'service_charge.persen';
  static const discountLimitPersen = 'discount.limit_persen';
  static const discountLimitNominal = 'discount.limit_nominal';
  static const roundingMode = 'pembulatan.mode';
  static const taxBaseIncludeService = 'transaction.tax_base_include_service';
  static const paymentTunaiEnabled = 'payment.tunai_enabled';
  static const paymentQrisEnabled = 'payment.qris_enabled';
  static const paymentQrisStaticImage = 'payment.qris_static_image';
  static const qrisMerchantName = 'qris.merchant_name';
  static const paymentTransferEnabled = 'payment.transfer_enabled';
  static const paymentBankNama = 'payment.bank_nama';
  static const paymentBankNomor = 'payment.bank_nomor';
  static const paymentBankPemilik = 'payment.bank_pemilik';
  static const paymentKartuEnabled = 'payment.kartu_enabled';
}
