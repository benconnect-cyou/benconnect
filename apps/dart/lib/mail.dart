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
    if (host == null ||
        host.isEmpty ||
        fromValue == null ||
        fromValue.isEmpty ||
        (username == null) != (password == null))
      return null;
    final port = int.tryParse(Platform.environment['SMTP_PORT'] ?? '') ?? 587;
    final localTest =
        host == '127.0.0.1' &&
        (Platform.environment['APP_ORIGIN'] ?? '').startsWith(
          'http://127.0.0.1:',
        );
    final match = RegExp(r'^\s*(.*?)\s*<([^<>]+)>\s*$').firstMatch(fromValue);
    final address = match == null
        ? Address(fromValue)
        : Address(match.group(2)!, match.group(1));
    return MailService._(
      SmtpServer(
        host,
        port: port,
        ssl: port == 465,
        allowInsecure: localTest,
        username: username,
        password: password,
      ),
      address,
    );
  }

  Future<void> sendTutorConsent(String to, String tutorName, Uri link) =>
      sendText(to, 'BenConnect: Zustimmung zur Tutorentätigkeit', '''Guten Tag,

Ihr Kind $tutorName hat sich bei BenConnect für eine Tätigkeit als Tutor beworben.

Mit unserem Tutorensystem möchten wir Schülerinnen und Schülern die Möglichkeit geben, Verantwortung zu übernehmen, ihr Wissen weiterzugeben und andere beim Lernen zu unterstützen. Tutoren können eigenständig Lerngruppen erstellen, organisieren und betreuen.

Die Tätigkeit als Tutor ist mit besonderen Verantwortlichkeiten verbunden. Dazu gehören die Übernahme der wirksam übertragenen Aufsichtspflicht, die Einhaltung der geltenden Vorschriften und der verantwortungsvolle Umgang mit den teilnehmenden Schülerinnen und Schülern. Bei schuldhaften Pflichtverletzungen kann unter den gesetzlichen Voraussetzungen eine persönliche Haftung entstehen.

Da Ihr Kind unter 18 Jahre alt ist, benötigen wir Ihr Einverständnis, bevor wir die Tutorenberechtigung freischalten können.

Alle Informationen zu den Aufgaben, Pflichten und Verantwortlichkeiten finden Sie in unserer Tutorenvereinbarung:

https://benconnect.cyou/tutorenvereinbarung

Bitte teilen Sie uns Ihre Entscheidung über den folgenden persönlichen Bestätigungslink mit:

$link

Die Tätigkeit als Tutor sowie die Beantragung und Freischaltung der Tutorenberechtigung sind kostenlos.

Nach Ihrer Zustimmung prüfen wir die Bewerbung Ihres Kindes und informieren es über die weiteren Schritte.

Bei Fragen oder Unklarheiten können Sie sich gerne direkt an unsere Tutorenverwaltung wenden.

Wir freuen uns über das Interesse Ihres Kindes, sich aktiv in die BenConnect-Gemeinschaft einzubringen.

Mit freundlichen Grüßen

Ihr BenConnect-Team

Tutorenverwaltung und Elternkontakt

E-Mail: tutoren@benconnect.cyou
Website: https://benconnect.cyou
''');

  Future<void> sendText(
    String to,
    String subject,
    String text, {
    String? messageId,
  }) async {
    final message = Message()
      ..from = from
      ..recipients.add(to)
      ..subject = subject
      ..text = text;
    if (messageId != null) message.headers['Message-ID'] = messageId;
    await send(message, server, timeout: const Duration(seconds: 30));
  }
}
