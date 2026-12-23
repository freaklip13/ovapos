import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/db/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/utils/money_formatter.dart';
import '../../auth/state/session_notifier.dart';
import '../data/export_service.dart';
import '../data/report_service.dart';

class SalesReportPage extends ConsumerStatefulWidget {
  const SalesReportPage({super.key, this.initialFrom, this.initialTo});

  final String? initialFrom;
  final String? initialTo;

  @override
  ConsumerState<SalesReportPage> createState() => _SalesReportPageState();
}

class _SalesReportPageState extends ConsumerState<SalesReportPage> {
  late DateTime _from;
  late DateTime _to;
  String? _kasirId;
  String? _metode;
  String? _sumber;
  String _groupBy = 'hari';
  SalesReport? _report;
  List<User> _users = const [];
  bool _loading = true;
  int _sortIndex = 0;
  bool _sortAsc = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _from = _parseDate(widget.initialFrom, today);
    _to = _parseDate(widget.initialTo, today);
    _loadUsers();
    _load();
  }

  DateTime _parseDate(String? value, DateTime fallback) {
    if (value == null) return fallback;
    if (value == 'today') return fallback;
    if (value == '7days') return fallback.subtract(const Duration(days: 6));
    if (value == '30days') return fallback.subtract(const Duration(days: 29));
    return DateTime.tryParse(value) ?? fallback;
  }

  Future<void> _loadUsers() async {
    final users = await ref.read(authRepositoryProvider).listUsers(activeOnly: false);
    if (mounted) setState(() => _users = users);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final report = await ref.read(reportServiceProvider).salesReport(
            from: _from,
            to: _to,
            kasirId: _kasirId,
            metodeBayar: _metode,
            sumberOrder: _sumber,
            groupBy: _groupBy,
          );
      if (mounted) setState(() => _report = report);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      initialDateRange: DateTimeRange(start: _from, end: _to),
    );
    if (picked != null) {
      setState(() {
        _from = picked.start;
        _to = picked.end;
      });
      await _load();
    }
  }

  List<SalesReportRow> get _sortedRows {
    final rows = [...?_report?.rows];
    int value(SalesReportRow row) => switch (_sortIndex) {
          0 => row.periode.millisecondsSinceEpoch,
          1 => row.transaksiCount,
          2 => row.omzet,
          3 => row.totalDiterima,
          4 => row.diskon,
          5 => row.pajak,
          6 => row.refund,
          7 => row.voidCount,
          _ => 0,
        };
    rows.sort((a, b) => _sortAsc ? value(a).compareTo(value(b)) : value(b).compareTo(value(a)));
    return rows;
  }

  String _date(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year}';
  }

  String _dateKey(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)}';
  }

  DateTime _periodEnd(SalesReportRow row) {
    if (_groupBy == 'minggu') return row.periode.add(const Duration(days: 6));
    if (_groupBy == 'bulan') return DateTime(row.periode.year, row.periode.month + 1, 0);
    return row.periode;
  }

  Future<void> _export(String type) async {
    final report = _report;
    if (report == null) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final settings = await ref.read(settingsRepositoryProvider).getAll();
      final logo = await ref.read(imageServiceProvider).resolveImage(settings[SettingsKeys.storeLogoPath]);
      final user = ref.read(sessionProvider).user;
      final filters = <String>[
        if (_kasirId != null)
          'Kasir: ${_users.firstWhere((u) => u.id == _kasirId, orElse: () => _users.first).nama}',
        if (_metode != null) 'Metode: $_metode',
        if (_sumber != null) 'Sumber: $_sumber',
      ];
      final contextExport = ExportContext(
        namaToko: settings[SettingsKeys.storeNama] ?? 'OvaPOS',
        alamat: settings[SettingsKeys.storeAlamat] ?? '',
        telepon: settings[SettingsKeys.storeTelepon] ?? '',
        logoPath: logo?.path,
        dicetakOleh: user?.nama ?? '-',
        dicetakAt: DateTime.now(),
        filterInfo: filters.isEmpty ? null : filters.join(' | '),
      );

      final service = ref.read(exportServiceProvider);
      final file = type == 'xlsx'
          ? await service.exportSalesXlsx(report, contextExport)
          : await service.exportSalesPdf(report, contextExport);

      if (mounted) Navigator.pop(context);
      await Share.shareXFiles([XFile(file.path)], subject: 'Laporan Penjualan');
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export gagal: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Penjualan'),
        actions: [
          PopupMenuButton<String>(
            onSelected: _export,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'xlsx', child: Text('Export XLSX')),
              PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
            ],
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ActionChip(label: const Text('Hari Ini'), onPressed: () {
                  final now = DateTime.now();
                  setState(() {
                    _from = DateTime(now.year, now.month, now.day);
                    _to = _from;
                  });
                  _load();
                }),
                ActionChip(label: const Text('7 Hari'), onPressed: () {
                  final now = DateTime.now();
                  setState(() {
                    _to = DateTime(now.year, now.month, now.day);
                    _from = _to.subtract(const Duration(days: 6));
                  });
                  _load();
                }),
                ActionChip(label: const Text('30 Hari'), onPressed: () {
                  final now = DateTime.now();
                  setState(() {
                    _to = DateTime(now.year, now.month, now.day);
                    _from = _to.subtract(const Duration(days: 29));
                  });
                  _load();
                }),
                ActionChip(label: const Text('Custom'), onPressed: _pickCustomRange),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Text('Periode: ${_date(_from)} - ${_date(_to)}')),
                TextButton(onPressed: _load, child: const Text('Terapkan')),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                DropdownButton<String?>(
                  value: _kasirId,
                  hint: const Text('Kasir'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Semua kasir')),
                    for (final user in _users)
                      DropdownMenuItem(value: user.id, child: Text(user.nama)),
                  ],
                  onChanged: (value) => setState(() => _kasirId = value),
                ),
                DropdownButton<String?>(
                  value: _metode,
                  hint: const Text('Metode'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Semua metode')),
                    DropdownMenuItem(value: 'tunai', child: Text('Tunai')),
                    DropdownMenuItem(value: 'qris', child: Text('QRIS')),
                    DropdownMenuItem(value: 'transfer', child: Text('Transfer')),
                    DropdownMenuItem(value: 'kartu', child: Text('Kartu')),
                    DropdownMenuItem(value: 'campuran', child: Text('Campuran')),
                  ],
                  onChanged: (value) => setState(() => _metode = value),
                ),
                DropdownButton<String?>(
                  value: _sumber,
                  hint: const Text('Sumber'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Semua sumber')),
                    DropdownMenuItem(value: 'pos', child: Text('POS')),
                    DropdownMenuItem(value: 'gofood', child: Text('GoFood')),
                    DropdownMenuItem(value: 'grabfood', child: Text('GrabFood')),
                    DropdownMenuItem(value: 'shopeefood', child: Text('ShopeeFood')),
                  ],
                  onChanged: (value) => setState(() => _sumber = value),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final entry in const {'hari': 'Hari', 'minggu': 'Minggu', 'bulan': 'Bulan'}.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: _groupBy == entry.key,
                    onSelected: (_) {
                      setState(() => _groupBy = entry.key);
                      _load();
                    },
                  ),
              ],
            ),
            const Divider(height: 24),
            if (report != null) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _summary('Omzet', formatRupiah(report.omzetTotal)),
                  _summary('Diterima', formatRupiah(report.totalDiterima)),
                  _summary('Transaksi', '${report.transaksiCount}'),
                  _summary('Item', '${report.itemTerjual}'),
                  _summary('Diskon', formatRupiah(report.diskonTotal)),
                  _summary('Pajak', formatRupiah(report.pajakTotal)),
                  _summary('Refund', formatRupiah(report.refundTotal)),
                  _summary('Void', '${report.voidCount}'),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (report == null || report.rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: Text('Tidak ada transaksi di periode ini.')),
              )
            else
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  sortColumnIndex: _sortIndex,
                  sortAscending: _sortAsc,
                  columns: [
                    _column('Periode', 0),
                    _column('Transaksi', 1),
                    _column('Omzet', 2),
                    _column('Total', 3),
                    _column('Diskon', 4),
                    _column('Pajak', 5),
                    _column('Refund', 6),
                    _column('Void', 7),
                  ],
                  rows: [
                    for (final row in _sortedRows)
                      DataRow(
                        cells: [
                          DataCell(Text(_date(row.periode))),
                          DataCell(Text('${row.transaksiCount}')),
                          DataCell(Text(formatRupiah(row.omzet))),
                          DataCell(Text(formatRupiah(row.totalDiterima))),
                          DataCell(Text(formatRupiah(row.diskon))),
                          DataCell(Text(formatRupiah(row.pajak))),
                          DataCell(Text(formatRupiah(row.refund))),
                          DataCell(Text('${row.voidCount}')),
                        ],
                        onSelectChanged: (_) => context.push(
                          '/transactions?from=${_dateKey(row.periode)}&to=${_dateKey(_periodEnd(row))}',
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  DataColumn _column(String label, int index) {
    return DataColumn(
      label: Text(label),
      onSort: (columnIndex, ascending) {
        setState(() {
          _sortIndex = columnIndex;
          _sortAsc = ascending;
        });
      },
    );
  }

  Widget _summary(String label, String value) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
