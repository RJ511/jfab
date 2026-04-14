/// All platforms delegate email sending to the central db_server via HTTP,
/// mirroring the database architecture. The server holds SMTP credentials.
library;

export 'email_service_web.dart';
