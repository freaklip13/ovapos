enum PaymentMethod { tunai, qris, transfer, kartu }

extension PaymentMethodX on PaymentMethod {
  String get kode => name;

  String get label => switch (this) {
        PaymentMethod.tunai => 'Tunai',
        PaymentMethod.qris => 'QRIS',
        PaymentMethod.transfer => 'Transfer Bank',
        PaymentMethod.kartu => 'Kartu',
      };
}

class PaymentInput {
  const PaymentInput({
    required this.method,
    required this.jumlah,
    this.referensi,
    this.catatan,
  });

  final PaymentMethod method;
  final int jumlah;
  final String? referensi;
  final String? catatan;
}
