import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// UUID v4 untuk primary key yang dibuat aplikasi.
String newId() => _uuid.v4();
