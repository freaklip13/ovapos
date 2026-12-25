import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/permission_service.dart';
import '../../core/db/database.dart';
import '../../core/utils/image_service.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/data/pin_service.dart';
import '../../features/backup/data/backup_service.dart';
import '../../features/backup/data/export_data_service.dart';
import '../../features/backup/data/restore_service.dart';
import '../../features/categories/data/category_repository.dart';
import '../../features/printing/data/ble_printer_transport.dart';
import '../../features/printing/data/escpos_service.dart';
import '../../features/printing/data/print_job_service.dart';
import '../../features/printing/data/print_service.dart';
import '../../features/printing/data/printer_transport.dart';
import '../../features/products/data/bom_service.dart';
import '../../features/products/data/product_repository.dart';
import '../../features/reports/data/export_service.dart';
import '../../features/reports/data/report_service.dart';
import '../../features/sales/data/checkout_service.dart';
import '../../features/sales/data/calculation_service.dart';
import '../../features/sales/data/table_repository.dart';
import '../../features/settings/data/settings_repository.dart';
import '../../features/settings/data/tax_discount_settings_service.dart';
import '../../features/shift/data/shift_repository.dart';
import '../../features/transactions/data/transaction_number.dart';
import '../../features/transactions/data/transaction_repository.dart';
import '../../features/transactions/data/void_service.dart';
import '../../features/transactions/data/refund_service.dart';
import '../../features/vouchers/data/voucher_repository.dart';

class DatabaseNotifier extends Notifier<AppDatabase> {
  @override
  AppDatabase build() => throw UnimplementedError('Override di main.dart');

  void replace(AppDatabase newDb) {
    state = newDb;
  }
}

final databaseProvider = NotifierProvider<DatabaseNotifier, AppDatabase>(DatabaseNotifier.new);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(databaseProvider));
});

final pinServiceProvider = Provider<PinService>((ref) {
  return PinService(ref.watch(databaseProvider), ref.watch(authRepositoryProvider));
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  return PermissionService(ref.watch(databaseProvider));
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(databaseProvider));
});

final taxDiscountSettingsServiceProvider = Provider<TaxDiscountSettingsService>((ref) {
  return TaxDiscountSettingsService(
    ref.watch(databaseProvider),
    ref.watch(settingsRepositoryProvider),
  );
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(ref.watch(databaseProvider));
});

final bomServiceProvider = Provider<BomService>((ref) {
  return BomService(ref.watch(databaseProvider));
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(databaseProvider));
});

final imageServiceProvider = Provider<ImageService>((ref) => ImageService());

final transactionNumberServiceProvider = Provider<TransactionNumberService>((ref) {
  return const TransactionNumberService();
});

final checkoutServiceProvider = Provider<CheckoutService>((ref) {
  return CheckoutService(
    ref.watch(databaseProvider),
    ref.watch(transactionNumberServiceProvider),
  );
});

final tableRepositoryProvider = Provider<TableRepository>((ref) {
  return TableRepository(ref.watch(databaseProvider));
});

final shiftRepositoryProvider = Provider<ShiftRepository>((ref) {
  return ShiftRepository(ref.watch(databaseProvider));
});

final activeShiftProvider = FutureProvider<Shift?>((ref) {
  return ref.watch(shiftRepositoryProvider).findActiveByDevice();
});

final calculationServiceProvider = Provider<CalculationService>((ref) {
  return const CalculationService();
});

final voucherRepositoryProvider = Provider<VoucherRepository>((ref) {
  return VoucherRepository(ref.watch(databaseProvider));
});

final reportServiceProvider = Provider<ReportService>((ref) {
  return ReportService(ref.watch(databaseProvider));
});

final exportServiceProvider = Provider<ExportService>((ref) => ExportService());

final backupServiceProvider = Provider<BackupService>((ref) {
  return BackupService(ref.watch(databaseProvider), ref.watch(settingsRepositoryProvider));
});

final restoreServiceProvider = Provider<RestoreService>((ref) {
  return RestoreService(ref.watch(databaseProvider), ref.watch(backupServiceProvider));
});

final exportDataServiceProvider = Provider<ExportDataService>((ref) {
  return ExportDataService(ref.watch(databaseProvider));
});

final calculationConfigProvider = FutureProvider<CalculationConfig>((ref) async {
  final all = await ref.watch(settingsRepositoryProvider).getAll();
  return CalculationConfig.fromSettings(all);
});

final appSettingsProvider = FutureProvider<Map<String, String>>((ref) async {
  return ref.watch(settingsRepositoryProvider).getAll();
});

final printerConnectionProvider = Provider<PrinterConnection>((ref) {
  return BlePrinterTransport();
});

final printJobServiceProvider = Provider<PrintJobService>((ref) {
  return PrintJobService(ref.watch(databaseProvider));
});

final printServiceProvider = Provider<PrintService>((ref) {
  return PrintService(
    jobs: ref.watch(printJobServiceProvider),
    escpos: const EscPosService(),
    transport: ref.watch(printerConnectionProvider),
    db: ref.watch(databaseProvider),
  );
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(databaseProvider));
});

final voidServiceProvider = Provider<VoidService>((ref) {
  return VoidService(ref.watch(databaseProvider));
});

final refundServiceProvider = Provider<RefundService>((ref) {
  return RefundService(ref.watch(databaseProvider));
});
