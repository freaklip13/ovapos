import 'package:ovapos/core/db/database.dart';
import 'package:ovapos/core/di/providers.dart';

class TestDatabaseNotifier extends DatabaseNotifier {
  TestDatabaseNotifier(this.db);

  final AppDatabase db;

  @override
  AppDatabase build() => db;
}
