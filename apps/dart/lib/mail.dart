import 'dart:io';

import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

class MailService {
  MailService._(this.server, this.from);

  final SmtpServer server;
  final Address from;

  static MailService? fromEnvironment() {
    final host = Platform.environment['SMTP_HOST'];
    final fromValue = Platform.environment['MAIL_FROM'];
    final username = Platform.environment['SMTP_USER'];
    final password = Platform.environment['SMTP_PASSWORD'];
    if (host == null || host.isEmpty || fromValue == null || fromValue.isEmpty ||
        (username == null) != (password == null)) return null;
    final port = int.tryParse(Platform.environment['SMTP_PORT'] ?? '') ?? 587;
    final localTest = host == '127.0.0.1' &&
        (Platform.environment['APP_ORIGIN'] ?? '').startsWith('http://127.0.0.1:');
    final match = RegExp(r'^\s*(.*?)\s*<([^<>]+)>\s*$').firstMatch(fromValue);
    final address = match == null ? Address(fromValue) : Address(match.group(2)!, match.group(1));
    return MailService._(SmtpServer(host, port: port, ssl: port == 465,
      allowInsecure: localTest, username: username, password: password), address);
  }

  Future<void> sendText(String to, String subject, String text, {String? messageId}) async {
    final message = Message()
      ..from = from
      ..recipients.add(to)
      ..subject = subject
      ..text = text;
    if (messageId != null) message.headers['Message-ID'] = messageId;
    await send(message, server, timeout: const Duration(seconds: 30));
  }
}
