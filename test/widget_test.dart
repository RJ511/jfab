import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() async {
    // In the test environment (native Dart VM) we must initialise the FFI
    // factory explicitly; this is the same path taken by db_init_native.dart.
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('database factory initialises without error', () {
    expect(databaseFactory, isNotNull);
  });
}
