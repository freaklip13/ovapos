import 'package:drift/native.dart';
import 'package:ovapos/core/db/database.dart';

AppDatabase createInMemoryDb() => AppDatabase(NativeDatabase.memory());
