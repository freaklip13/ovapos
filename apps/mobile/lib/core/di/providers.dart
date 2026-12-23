import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/db/database.dart';
import '../../features/products/data/product_repository.dart';
import '../../features/settings/data/settings_repository.dart';
import '../../features/transactions/data/transaction_repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Override di main.dart');
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(databaseProvider));
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(ref.watch(databaseProvider));
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(databaseProvider));
});
