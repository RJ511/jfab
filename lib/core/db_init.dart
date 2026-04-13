/// Conditional import entry-point.
/// The Dart compiler picks the right implementation at compile time:
///   - dart.library.io   → native (Android, iOS, Windows, Linux, macOS)
///   - dart.library.html → web
library;

export 'db_init_stub.dart'
    if (dart.library.io) 'db_init_native.dart'
    if (dart.library.html) 'db_init_web.dart';
