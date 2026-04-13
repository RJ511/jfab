/// Conditional import: native uses SMTP directly; web delegates to db_server.
library;

export 'email_service_native.dart'
    if (dart.library.html) 'email_service_web.dart';
