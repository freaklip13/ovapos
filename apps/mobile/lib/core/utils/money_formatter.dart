/// Format Rupiah integer: `1234567` -> `Rp 1.234.567`.
///
/// Uang selalu integer (tidak pernah double). Nilai negatif diformat
/// `-Rp 1.000`.
String formatRupiah(int amount) {
  final isNegative = amount < 0;
  final digits = amount.abs().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[i]);
  }

  return '${isNegative ? '-' : ''}Rp $buffer';
}
