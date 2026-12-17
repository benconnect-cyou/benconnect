import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Einladungslinks tragen 32 Zufallsbytes als base64url ohne Auffüllzeichen.
final _inviteTokenPattern = RegExp(r'^[A-Za-z0-9_-]{43}$');

bool groupInviteTokenValid(String token) => _inviteTokenPattern.hasMatch(token);

/// Gespeichert wird nur dieser SHA-256-Digest, nie der Klartext-Link.
String groupInviteDigest(String token) =>
    sha256.convert(utf8.encode(token)).toString();

/// Suchmuster für Nutzernamen. Platzhalter aus der Eingabe werden wörtlich gesucht.
String groupNameSearchPattern(String query) {
  final escaped = query.replaceAllMapped(
    RegExp(r'[\\%_]'),
    (match) => '\\${match[0]}',
  );
  return '%$escaped%';
}
