import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ovapos/core/di/providers.dart';
import 'package:ovapos/features/products/ui/product_form_page.dart';

import 'helpers/db_helper.dart';
import 'helpers/test_database_notifier.dart';

void main() {
  testWidgets('form produk: tipe Bahan Baku menyembunyikan Harga Jual & resep', (tester) async {
    final db = createInMemoryDb();
    addTearDown(db.close);
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWith(() => TestDatabaseNotifier(db))],
        child: const MaterialApp(home: ProductFormPage()),
      ),
    );
    await tester.pumpAndSettle();

    // Tipe default retail: ada Harga Jual dan section resep.
    expect(find.text('Harga Jual'), findsOneWidget);
    expect(find.text('Resep / Bahan Baku (BOM)'), findsOneWidget);

    await tester.ensureVisible(find.text('Retail'));
    await tester.tap(find.text('Retail'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bahan Baku').last);
    await tester.pumpAndSettle();

    expect(find.text('Harga Jual'), findsNothing);
    expect(find.textContaining('tidak dijual langsung'), findsOneWidget);
    expect(find.text('Harga Modal / HPP per gram'), findsOneWidget);
    expect(find.text('Resep / Bahan Baku (BOM)'), findsNothing);
  });
}
