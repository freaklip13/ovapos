enum ReportPreset { today, last7Days, last30Days, thisMonth, custom }

class ReportPeriod {
  const ReportPeriod(this.from, this.to);

  final DateTime from;
  final DateTime to;

  static ReportPeriod resolve(ReportPreset preset, {DateTime? now}) {
    final base = now ?? DateTime.now();
    final today = DateTime(base.year, base.month, base.day);
    return switch (preset) {
      ReportPreset.today => ReportPeriod(today, today),
      ReportPreset.last7Days => ReportPeriod(today.subtract(const Duration(days: 6)), today),
      ReportPreset.last30Days => ReportPeriod(today.subtract(const Duration(days: 29)), today),
      ReportPreset.thisMonth => ReportPeriod(DateTime(today.year, today.month, 1), today),
      ReportPreset.custom => ReportPeriod(today, today),
    };
  }
}
