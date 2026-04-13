import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

class EmailService {
  static final EmailService instance = EmailService._();
  EmailService._();

  /// Sends an email via SMTP.
  ///
  /// [host] and [port] default to Gmail (smtp.gmail.com:587 / STARTTLS).
  /// For Gmail with 2-step verification, use an App Password.
  Future<void> enviar({
    required String remetente,
    required String senha,
    required List<String> para,
    required List<String> cc,
    required String assunto,
    required String corpo,
    String host = 'smtp.gmail.com',
    int porta = 587,
    bool ssl = false,
  }) async {
    final smtp = SmtpServer(
      host,
      port: porta,
      ssl: ssl,
      username: remetente,
      password: senha,
    );

    final message = Message()
      ..from = Address(remetente)
      ..recipients.addAll(para)
      ..ccRecipients.addAll(cc)
      ..subject = assunto
      ..text = corpo;

    await send(message, smtp);
  }
}
