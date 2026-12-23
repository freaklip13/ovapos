import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/auth/state/session_notifier.dart';
import '../features/auth/ui/login_page.dart';
import '../features/auth/ui/change_pin_page.dart';
import '../features/auth/ui/setup_owner_page.dart';
import '../features/categories/ui/category_form_page.dart';
import '../features/categories/ui/category_list_page.dart';
import '../features/home/ui/home_page.dart';
import '../features/products/ui/product_detail_page.dart';
import '../features/products/ui/product_form_page.dart';
import '../features/products/ui/product_list_page.dart';
import '../features/reports/ui/by_cashier_report_page.dart';
import '../features/reports/ui/by_category_report_page.dart';
import '../features/reports/ui/by_hour_report_page.dart';
import '../features/reports/ui/by_payment_report_page.dart';
import '../features/reports/ui/cash_report_page.dart';
import '../features/reports/ui/dashboard_page.dart';
import '../features/reports/ui/profit_report_page.dart';
import '../features/reports/ui/report_index_page.dart';
import '../features/reports/ui/sales_report_page.dart';
import '../features/reports/ui/stock_report_page.dart';
import '../features/sales/ui/barcode_scanner_page.dart';
import '../features/sales/ui/payment_page.dart';
import '../features/sales/ui/receipt_page.dart';
import '../features/sales/ui/sales_page.dart';
import '../features/settings/ui/backup_settings_page.dart';
import '../features/settings/ui/general_settings_page.dart';
import '../features/settings/ui/payment_settings_page.dart';
import '../features/settings/ui/printer_settings_page.dart';
import '../features/settings/ui/settings_index_page.dart';
import '../features/settings/ui/store_settings_page.dart';
import '../features/shift/ui/cash_movement_page.dart';
import '../features/shift/ui/close_shift_page.dart';
import '../features/shift/ui/open_shift_page.dart';
import '../features/shift/ui/shift_list_page.dart';
import '../features/transactions/ui/refund_page.dart';
import '../features/transactions/ui/transaction_detail_page.dart';
import '../features/transactions/ui/transaction_list_page.dart';
import '../features/vouchers/ui/voucher_form_page.dart';
import '../features/vouchers/ui/voucher_list_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final user = ref.watch(sessionProvider.select((s) => s.user));
  final permissions = ref.watch(sessionProvider.select((s) => s.permissions));
  final hasOwner = ref.watch(hasOwnerProvider);

  return GoRouter(
    initialLocation: '/',
    redirect: (context, state) {
      final location = state.matchedLocation;
      final isAuthenticated = user != null;
      final isAuthRoute = location == '/login' || location == '/setup';

      if (!hasOwner) {
        return location == '/setup' ? null : '/setup';
      }
      if (location == '/setup') {
        return isAuthenticated ? '/home' : '/login';
      }
      if (!isAuthenticated && !isAuthRoute) {
        return '/login';
      }
      if (isAuthenticated && location == '/login') {
        return '/home';
      }
      if (isAuthenticated) {
        final required = _requiredPermission(location);
        if (required != null && !permissions.contains(required)) {
          return '/home';
        }
      }
      return null;
    },
    routes: [
      GoRoute(path: '/setup', builder: (_, __) => const SetupOwnerPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/home', builder: (_, __) => const HomePage()),
      GoRoute(path: '/settings/change-pin', builder: (_, __) => const ChangePinPage()),
      GoRoute(path: '/products', builder: (_, __) => const ProductListPage()),
      GoRoute(path: '/products/new', builder: (_, __) => const ProductFormPage()),
      GoRoute(
        path: '/products/edit/:id',
        builder: (_, state) => ProductFormPage(productId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/products/detail/:id',
        builder: (_, state) => ProductDetailPage(productId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/sales', builder: (_, __) => const SalesPage()),
      GoRoute(path: '/sales/scan', builder: (_, __) => const BarcodeScannerPage()),
      GoRoute(path: '/sales/payment', builder: (_, __) => const PaymentPage()),
      GoRoute(
        path: '/sales/receipt/:id',
        builder: (_, state) => ReceiptPage(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/transactions', builder: (_, state) {
        final query = state.uri.queryParameters;
        return TransactionListPage(initialFrom: query['from'], initialTo: query['to']);
      }),
      GoRoute(
        path: '/transactions/detail/:id',
        builder: (_, state) => TransactionDetailPage(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/transactions/refund/:id',
        builder: (_, state) => RefundPage(transactionId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/vouchers', builder: (_, __) => const VoucherListPage()),
      GoRoute(path: '/vouchers/new', builder: (_, __) => const VoucherFormPage()),
      GoRoute(
        path: '/vouchers/edit/:id',
        builder: (_, state) => VoucherFormPage(voucherId: state.pathParameters['id']),
      ),
      GoRoute(path: '/settings/payment', builder: (_, __) => const PaymentSettingsPage()),
      GoRoute(path: '/settings/printer', builder: (_, __) => const PrinterSettingsPage()),
      GoRoute(path: '/dashboard', builder: (_, __) => const DashboardPage()),
      GoRoute(path: '/reports', builder: (_, __) => const ReportIndexPage()),
      GoRoute(
        path: '/reports/sales',
        builder: (_, state) {
          final query = state.uri.queryParameters;
          return SalesReportPage(initialFrom: query['from'], initialTo: query['to']);
        },
      ),
      GoRoute(path: '/reports/profit', builder: (_, __) => const ProfitReportPage()),
      GoRoute(path: '/reports/stock', builder: (_, __) => const StockReportPage()),
      GoRoute(path: '/reports/cash', builder: (_, __) => const CashReportPage()),
      GoRoute(path: '/reports/by-cashier', builder: (_, __) => const ByCashierReportPage()),
      GoRoute(path: '/reports/by-payment', builder: (_, __) => const ByPaymentReportPage()),
      GoRoute(path: '/reports/by-category', builder: (_, __) => const ByCategoryReportPage()),
      GoRoute(path: '/reports/by-hour', builder: (_, __) => const ByHourReportPage()),
      GoRoute(path: '/settings', builder: (_, __) => const SettingsIndexPage()),
      GoRoute(path: '/settings/store', builder: (_, __) => const StoreSettingsPage()),
      GoRoute(path: '/settings/general', builder: (_, __) => const GeneralSettingsPage()),
      GoRoute(path: '/settings/backup', builder: (_, __) => const BackupSettingsPage()),
      GoRoute(path: '/shift', builder: (_, __) => const ShiftListPage()),
      GoRoute(path: '/shift/open', builder: (_, __) => const OpenShiftPage()),
      GoRoute(path: '/shift/close', builder: (_, __) => const CloseShiftPage()),
      GoRoute(path: '/shift/cash-movement', builder: (_, __) => const CashMovementPage()),
      GoRoute(path: '/categories', builder: (_, __) => const CategoryListPage()),
      GoRoute(path: '/categories/new', builder: (_, __) => const CategoryFormPage()),
      GoRoute(
        path: '/categories/edit/:id',
        builder: (_, state) => CategoryFormPage(categoryId: state.pathParameters['id']),
      ),
    ],
  );
});

String? _requiredPermission(String location) {
  if (location == '/settings/change-pin') {
    return null;
  }
  if (location == '/products') {
    return 'product.view';
  }
  if (location == '/products/new') {
    return 'product.create';
  }
  if (location.startsWith('/products/edit/')) {
    return 'product.edit';
  }
  if (location.startsWith('/products/detail/')) {
    return 'product.view';
  }
  if (location == '/sales' || location == '/sales/payment' || location == '/sales/scan') {
    return 'transaction.create';
  }
  if (location.startsWith('/sales/receipt/') ||
      location == '/transactions' ||
      location.startsWith('/transactions/detail/')) {
    return 'transaction.view.own';
  }
  if (location.startsWith('/transactions/refund/')) {
    return 'transaction.refund';
  }
  if (location == '/reports/profit') {
    return 'report.profit';
  }
  if (location == '/dashboard' || location == '/reports' || location.startsWith('/reports/')) {
    return 'report.sales';
  }
  if (location == '/shift' || location == '/shift/open') {
    return 'shift.open';
  }
  if (location == '/shift/close') {
    return 'shift.close';
  }
  if (location == '/shift/cash-movement') {
    return 'cash.movement';
  }
  if (location == '/settings' || location.startsWith('/settings/')) {
    return 'settings.manage';
  }
  if (location == '/vouchers' ||
      location == '/vouchers/new' ||
      location.startsWith('/vouchers/edit/') ||
      location == '/settings/payment' ||
      location == '/settings/printer') {
    return 'settings.manage';
  }
  if (location == '/categories' ||
      location == '/categories/new' ||
      location.startsWith('/categories/edit/')) {
    return 'category.manage';
  }
  return null;
}
