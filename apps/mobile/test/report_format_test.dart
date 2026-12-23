import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/features/reports/ui/widgets/report_format.dart';

void main() {
  test('formatPercent memakai koma dan 1 desimal', () {
    expect(formatPercent(25.3), '25,3%');
  });

  test('formatPercent 100', () {
    expect(formatPercent(100), '100,0%');
  });

  test('formatPercent 0', () {
    expect(formatPercent(0), '0,0%');
  });
}
