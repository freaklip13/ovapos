import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/auth/permission_service.dart';
import '../../core/db/database.dart';
import '../../core/utils/image_service.dart';
import '../../features/auth/data/auth_repository.dart';
import '../../features/categories/data/category_repository.dart';
import '../../features/products/data/product_repository.dart';
import '../../features/settings/data/settings_repository.dart';
import '../../features/transactions/data/transaction_repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  throw UnimplementedError('Override di main.dart');
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(databaseProvider));
});

final permissionServiceProvider = Provider<PermissionService>((ref) {
  return PermissionService(ref.watch(databaseProvider));
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return SettingsRepository(ref.watch(databaseProvider));
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(ref.watch(databaseProvider));
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(databaseProvider));
});

final imageServiceProvider = Provider<ImageService>((ref) => ImageService());

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(databaseProvider));
});
