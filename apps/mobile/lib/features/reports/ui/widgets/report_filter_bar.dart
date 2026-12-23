import 'package:flutter/material.dart';

import 'report_period.dart';

class ReportFilterBar extends StatelessWidget {
  const ReportFilterBar({
    super.key,
    required this.preset,
    required this.period,
    required this.onPresetChanged,
    required this.onCustomRange,
    this.extraFilters = const [],
    this.onApply,
  });

  final ReportPreset preset;
  final ReportPeriod period;
  final void Function(ReportPreset preset, ReportPeriod period) onPresetChanged;
  final void Function(ReportPeriod period) onCustomRange;
  final List<Widget> extraFilters;
  final VoidCallback? onApply;

  String _label(ReportPreset p) => switch (p) {
        ReportPreset.today => 'Hari Ini',
        ReportPreset.last7Days => '7 Hari',
        ReportPreset.last30Days => '30 Hari',
        ReportPreset.thisMonth => 'Bulan Ini',
        ReportPreset.custom => 'Custom',
      };

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final option in ReportPreset.values)
              ChoiceChip(
                label: Text(_label(option)),
                selected: preset == option,
                onSelected: (_) {
                  if (option == ReportPreset.custom) {
                    _pickRange(context);
                  } else {
                    onPresetChanged(option, ReportPeriod.resolve(option));
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(child: Text('Periode: ${_date(period.from)} - ${_date(period.to)}')),
            if (onApply != null) TextButton(onPressed: onApply, child: const Text('Terapkan')),
          ],
        ),
        if (extraFilters.isNotEmpty)
          Wrap(spacing: 8, runSpacing: 4, children: extraFilters),
      ],
    );
  }

  Future<void> _pickRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: period.from, end: period.to),
    );
    if (picked != null) {
      onCustomRange(ReportPeriod(picked.start, picked.end));
    }
  }
}
