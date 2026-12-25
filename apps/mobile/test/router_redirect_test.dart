import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/app/router_redirect.dart';

void main() {
  const allPermissions = {
    'product.view',
    'transaction.create',
    'transaction.view.own',
    'report.sales',
    'report.profit',
    'settings.manage',
  };

  String? resolve(String location, {bool isAuth = true, bool hasOwner = true, Set<String> permissions = allPermissions}) {
    return resolveRedirect(
      location: location,
      isAuthenticated: isAuth,
      hasOwner: hasOwner,
      permissions: permissions,
    );
  }

  test('root "/" saat belum login → /login', () {
    expect(resolve('/', isAuth: false), '/login');
  });

  test('root "/" saat sudah login → /home (fix GoException)', () {
    expect(resolve('/'), '/home');
  });

  test('location kosong diperlakukan seperti root', () {
    expect(resolve(''), '/home');
  });

  test('/login saat belum login → null', () {
    expect(resolve('/login', isAuth: false), equals(null));
  });

  test('/setup saat belum login dan belum ada owner → null', () {
    expect(resolve('/setup', isAuth: false, hasOwner: false), equals(null));
  });

  test('/setup saat owner sudah ada dan belum login → /login', () {
    expect(resolve('/setup', isAuth: false), '/login');
  });

  test('/login saat sudah login → /home', () {
    expect(resolve('/login'), '/home');
  });

  test('/home saat sudah login → null', () {
    expect(resolve('/home'), equals(null));
  });

  test('/products saat sudah login dan punya permission → null', () {
    expect(resolve('/products'), equals(null));
  });

  test('/products saat belum login → /login', () {
    expect(resolve('/products', isAuth: false), '/login');
  });

  test('/products tanpa permission → /home', () {
    expect(resolve('/products', permissions: const {}), '/home');
  });

  test('belum ada owner → /setup', () {
    expect(resolve('/home', hasOwner: false), '/setup');
  });

  test('/sales/cart butuh permission transaction.create', () {
    expect(resolve('/sales/cart'), equals(null));
    expect(resolve('/sales/cart', permissions: const {'product.view'}), '/home');
  });
}
