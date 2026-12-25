import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/di/providers.dart';
import 'package:ovapos/features/sales/data/calculation_service.dart';
import 'package:ovapos/features/sales/state/cart_notifier.dart';
import 'package:ovapos/features/sales/ui/cart_page.dart';

import 'helpers/db_helper.dart';
import 'helpers/test_database_notifier.dart';

void main() {
  Product product(int index) => Product(
        id: 'p$index',
        nama: 'Kopi $index',
        sku: 'K-$index',
        tipe: 'retail',
        satuan: 'pcs',
        hargaJual: 1000,
        hargaModal: 500,
        trackStock: false,
        stokMinimum: 0,
        isActive: true,
        isBahanBaku: false,
        syncStatus: 0,
        createdAt: '2026-12-25T00:00:00.000Z',
        updatedAt: '2026-12-25T00:00:00.000Z',
      );

  Future<ProviderContainer> buildContainer({required WidgetTester tester, required AppDatabase db}) async {
    final container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWith(() => TestDatabaseNotifier(db)),
        calculationConfigProvider.overrideWith((ref) async => const CalculationConfig()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: CartPage()),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('CartPage kosong menampilkan empty state dan Bayar nonaktif', (tester) async {
    final db = createInMemoryDb();
    addTearDown(db.close);

    await buildContainer(tester: tester, db: db);

    expect(find.text('Keranjang kosong. Tap untuk kembali ke katalog.'), findsOneWidget);
    expect(find.text('Ke Katalog'), findsOneWidget);
    final bayar = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Bayar'));
    expect(bayar.onPressed, isNull);
  });

  testWidgets('CartPage dengan item mengaktifkan tombol Bayar', (tester) async {
    final db = createInMemoryDb();
    addTearDown(db.close);
    final container = await buildContainer(tester: tester, db: db);
    await container.read(cartProvider.notifier).addProduct(product(1));
    await tester.pumpAndSettle();

    expect(find.text('Kopi 1'), findsOneWidget);
    expect(find.text('Item (1)'), findsOneWidget);
    final bayar = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Bayar'));
    expect(bayar.onPressed, isNotNull);
  });

  testWidgets('CartPage dengan 20 item tetap menampilkan tombol Bayar sticky', (tester) async {
    final db = createInMemoryDb();
    addTearDown(db.close);
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = await buildContainer(tester: tester, db: db);
    for (var i = 0; i < 20; i++) {
      await container.read(cartProvider.notifier).addProduct(product(i));
    }
    await tester.pumpAndSettle();

    expect(find.text('Item (20)'), findsOneWidget);
    expect(find.text('Bayar').hitTestable(), findsOneWidget);
    final bayar = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Bayar'));
    expect(bayar.onPressed, isNotNull);
  });

  testWidgets('CartPage dine in tanpa meja menonaktifkan tombol Bayar', (tester) async {
    final db = createInMemoryDb();
    addTearDown(db.close);
    final container = await buildContainer(tester: tester, db: db);
    await container.read(cartProvider.notifier).addProduct(product(1));
    container.read(cartProvider.notifier).setTipeOrder('dine_in');
    await tester.pumpAndSettle();

    expect(find.text('Pilih meja terlebih dahulu.'), findsOneWidget);
    final bayar = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Bayar'));
    expect(bayar.onPressed, isNull);
  });
}
