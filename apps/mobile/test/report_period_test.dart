import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/features/reports/ui/widgets/report_period.dart';

void main() {
  final now = DateTime(2026, 12, 23, 15, 30);

  test('today', () {
    final period = ReportPeriod.resolve(ReportPreset.today, now: now);
    expect(period.from, DateTime(2026, 12, 23));
    expect(period.to, DateTime(2026, 12, 23));
  });

  test('last 7 days', () {
    final period = ReportPeriod.resolve(ReportPreset.last7Days, now: now);
    expect(period.from, DateTime(2026, 12, 17));
    expect(period.to, DateTime(2026, 12, 23));
  });

  test('last 30 days', () {
    final period = ReportPeriod.resolve(ReportPreset.last30Days, now: now);
    expect(period.from, DateTime(2026, 11, 24));
    expect(period.to, DateTime(2026, 12, 23));
  });

  test('this month', () {
    final period = ReportPeriod.resolve(ReportPreset.thisMonth, now: now);
    expect(period.from, DateTime(2026, 12, 1));
    expect(period.to, DateTime(2026, 12, 23));
  });

  test('custom fallback ke hari ini', () {
    final period = ReportPeriod.resolve(ReportPreset.custom, now: now);
    expect(period.from, DateTime(2026, 12, 23));
    expect(period.to, DateTime(2026, 12, 23));
  });
}
