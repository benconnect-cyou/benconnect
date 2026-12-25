import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:postgres/postgres.dart';

import '../lib/mail.dart';
import '../lib/data.dart' show databasePoolUrl;

Future<void> main() async {
  final url = Platform.environment['DATABASE_URL'];
  final origin = Platform.environment['APP_ORIGIN'];
  final mail = MailService.fromEnvironment();
  if (url == null || origin == null || mail == null) {
    stderr.writeln(
      'DATABASE_URL, APP_ORIGIN and SMTP configuration are required.',
    );
    exitCode = 1;
    return;
  }
  final pool = Pool.withUrl(databasePoolUrl(url));
  var running = true;
  ProcessSignal.sigterm.watch().listen((_) => running = false);
  ProcessSignal.sigint.watch().listen((_) => running = false);
  while (running) {
    try {
      final lease =
          '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';
      final jobs = await pool.execute(
        Sql.named('''
        UPDATE "BookingMail" SET "leaseToken" = @lease,
          "dueAt" = CURRENT_TIMESTAMP AT TIME ZONE 'UTC' + interval '5 minutes',
          attempts = attempts + 1
        WHERE "bookingId" = (
          SELECT "bookingId" FROM "BookingMail"
          WHERE "sentAt" IS NULL AND "dueAt" <= CURRENT_TIMESTAMP AT TIME ZONE 'UTC'
          ORDER BY "dueAt" LIMIT 1 FOR UPDATE SKIP LOCKED
        ) RETURNING "bookingId", attempts, language
      '''),
        parameters: {'lease': lease},
      );
      if (jobs.isEmpty) {
        await Future<void>.delayed(const Duration(seconds: 2));
        continue;
      }
      final job = jobs.first.toColumnMap();
      final id = job['bookingId'] as String;
      final bookings = await pool.execute(
        Sql.named('''
        SELECT b.id, b.number, b."roomName", b."providerName", b.location,
          b.attendees, b.access, cast(b.status as text) AS status, u.email,
          to_char(b.start AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "startLocal",
          to_char(b."end" AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "endLocal"
        FROM "RoomBooking" b JOIN "User" u ON u.id = b."userId" WHERE b.id = @id
      '''),
        parameters: {'id': id},
      );
      if (bookings.isEmpty ||
          bookings.first.toColumnMap()['status'] != 'CONFIRMED') {
        await pool.execute(
          Sql.named('''
          DELETE FROM "BookingMail" WHERE "bookingId" = @id AND "leaseToken" = @lease
        '''),
          parameters: {'id': id, 'lease': lease},
        );
        continue;
      }
      final booking = bookings.first.toColumnMap();
      try {
        final en = job['language'] == 'en';
        final lines = en
            ? [
                'Booking reference: ${booking['number']}',
                'Room: ${booking['roomName']} – ${booking['providerName']}',
                'Location: ${booking['location']}',
                'Start: ${booking['startLocal']} (Europe/Berlin)',
                'End: ${booking['endLocal']} (Europe/Berlin)',
                'Participants: ${booking['attendees']}',
                'Access: ${booking['access']}',
                'View or cancel your booking: $origin/dashboard/bookings',
              ]
            : [
                'Buchungsnummer: ${booking['number']}',
                'Raum: ${booking['roomName']} – ${booking['providerName']}',
                'Ort: ${booking['location']}',
                'Beginn: ${booking['startLocal']} (Europe/Berlin)',
                'Ende: ${booking['endLocal']} (Europe/Berlin)',
                'Teilnehmende: ${booking['attendees']}',
                'Zugang: ${booking['access']}',
                'Buchung ansehen oder stornieren: $origin/dashboard/bookings',
              ];
        await mail.sendText(
          booking['email'] as String,
          en
              ? 'BenConnect – Free room booking confirmed'
              : 'BenConnect – Kostenlose Raumbuchung bestätigt',
          lines.join('\n'),
          messageId: '<booking-$id@${Uri.parse(origin).host}>',
        );
        await pool.execute(
          Sql.named('''
          UPDATE "BookingMail" SET "sentAt" = CURRENT_TIMESTAMP AT TIME ZONE 'UTC',
            "leaseToken" = NULL WHERE "bookingId" = @id AND "leaseToken" = @lease
        '''),
          parameters: {'id': id, 'lease': lease},
        );
      } catch (error) {
        stderr.writeln('booking_mail_retry attempts=${job['attempts']}');
        final attempts = job['attempts'] as int;
        final seconds = min(60 * pow(2, min(attempts, 10)).toInt(), 86400);
        await pool.execute(
          Sql.named('''
          UPDATE "BookingMail" SET "dueAt" = CURRENT_TIMESTAMP AT TIME ZONE 'UTC' +
            cast(@seconds as integer) * interval '1 second', "leaseToken" = NULL
          WHERE "bookingId" = @id AND "leaseToken" = @lease
        '''),
          parameters: {'id': id, 'lease': lease, 'seconds': seconds},
        );
      }
    } catch (error) {
      stderr.writeln('booking_worker_iteration_failed ${error.runtimeType}');
      await Future<void>.delayed(const Duration(seconds: 5));
    }
  }
  await pool.close();
}
