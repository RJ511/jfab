import 'dart:io';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Initialise sqflite on native targets.
/// On Android and iOS the default sqflite plugin handles everything
/// automatically; on Windows/Linux/macOS we need the FFI + desktop factory.
Future<void> initDatabase() async {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}
