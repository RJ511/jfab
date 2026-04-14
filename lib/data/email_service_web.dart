import 'dart:convert';

import 'package:http/http.dart' as http;

class EmailService {
  static final EmailService instance = EmailService._();
  EmailService._();

  /// Override the server URL at build/run time:
  ///   flutter run -d chrome --dart-define=SERVER_URL=http://100.x.x.x:8181
  static const _base = String.fromEnvironment(
    'SERVER_URL',
    defaultValue: 'https://alu-m.tail424d06.ts.net:8080',
  );

  /// Sends an email by calling the local db_server at POST /email/enviar.
  /// Credentials are never sent over the network — the server reads them
  /// from its own configuracoes table.
  Future<void> enviar({
    required String remetente,
    required String senha,
    required List<String> para,
    required List<String> cc,
    required String assunto,
    required String corpo,
    List<String> fotos = const [],
    String host = 'smtp.gmail.com',
    int porta = 587,
    bool ssl = false,
  }) async {
    // Only the message content is sent to the server.
    // SMTP credentials (remetente, senha, host, porta, ssl) stay local to
    // the server process and are never exposed in the browser network tab.
    final resp = await http.post(
      Uri.parse('$_base/email/enviar'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'para': para,
        'cc': cc,
        'assunto': assunto,
        'corpo': corpo,
        'fotos': fotos,
      }),
    );

    if (resp.statusCode != 200) {
      final body = jsonDecode(resp.body);
      throw Exception(body['error'] ?? 'Erro ao enviar email');
    }
  }
}
