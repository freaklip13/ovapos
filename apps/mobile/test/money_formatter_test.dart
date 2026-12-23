import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/utils/money_formatter.dart';

void main() {
  group('formatRupiah', () {
    test('0', () {
      expect(formatRupiah(0), 'Rp 0');
    });

    test('ribuan', () {
      expect(formatRupiah(1000), 'Rp 1.000');
    });

    test('juta', () {
      expect(formatRupiah(1000000), 'Rp 1.000.000');
    });

    test('miliar', () {
      expect(formatRupiah(1000000000), 'Rp 1.000.000.000');
    });

    test('negatif', () {
      expect(formatRupiah(-1000), '-Rp 1.000');
    });
  });
}
