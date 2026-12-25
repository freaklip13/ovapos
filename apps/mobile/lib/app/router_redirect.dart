/// Logika redirect router, dipisah agar dapat diuji tanpa widget.
String? resolveRedirect({
  required String location,
  required bool isAuthenticated,
  required bool hasOwner,
  required Set<String> permissions,
}) {
  if (!hasOwner) {
    return location == '/setup' ? null : '/setup';
  }
  if (location == '/' || location.isEmpty) {
    return isAuthenticated ? '/home' : '/login';
  }

  final isAuthRoute = location == '/login' || location == '/setup';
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
    final required = requiredPermission(location);
    if (required != null && !permissions.contains(required)) {
      return '/home';
    }
  }
  return null;
}

String? requiredPermission(String location) {
  if (location == '/settings/change-pin') {
    return null;
  }
  if (location == '/products') return 'product.view';
  if (location == '/products/new') return 'product.create';
  if (location.startsWith('/products/edit/')) return 'product.edit';
  if (location.startsWith('/products/detail/')) return 'product.view';
  if (location == '/sales' ||
      location == '/sales/cart' ||
      location == '/sales/payment' ||
      location == '/sales/scan') {
    return 'transaction.create';
  }
  if (location.startsWith('/sales/receipt/') ||
      location == '/transactions' ||
      location.startsWith('/transactions/detail/')) {
    return 'transaction.view.own';
  }
  if (location.startsWith('/transactions/refund/')) return 'transaction.refund';
  if (location == '/reports/profit') return 'report.profit';
  if (location == '/dashboard' || location == '/reports' || location.startsWith('/reports/')) {
    return 'report.sales';
  }
  if (location == '/shift' || location == '/shift/open') return 'shift.open';
  if (location == '/shift/close') return 'shift.close';
  if (location == '/shift/cash-movement') return 'cash.movement';
  if (location == '/vouchers' ||
      location == '/vouchers/new' ||
      location.startsWith('/vouchers/edit/') ||
      location == '/settings' ||
      location.startsWith('/settings/')) {
    return 'settings.manage';
  }
  if (location == '/categories' ||
      location == '/categories/new' ||
      location.startsWith('/categories/edit/')) {
    return 'category.manage';
  }
  return null;
}
