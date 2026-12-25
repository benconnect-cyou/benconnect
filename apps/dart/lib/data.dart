import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:argon2id/argon2id.dart';
import 'package:crypto/crypto.dart';
import 'package:postgres/postgres.dart';

import 'group_invitations.dart';
import 'mail.dart';

const tutorAgreementVersion = '2026-12-15';
const tutorResponsibilityVersion = '2026-12-15';

typedef UserAccount = ({String id, String name, String email, bool isAdmin});

Future<String> _hashPasswordAsync(String password) =>
    Isolate.run(() => Argon2id.hashPassword(password));

Future<bool> _verifyPasswordAsync(String password, String encoded) =>
    Isolate.run(() => Argon2id.verifyPassword(password, encoded));

class DataStore {
  DataStore(String databaseUrl, this.authSecret)
    : pool = Pool.withUrl(databasePoolUrl(databaseUrl));

  final Pool pool;
  final String authSecret;

  Future<List<Map<String, dynamic>>> rows(
    String sql, [
    Map<String, dynamic> parameters = const {},
  ]) async {
    final result = await pool.execute(Sql.named(sql), parameters: parameters);
    return result.map((row) => row.toColumnMap()).toList();
  }

  Iterable<String> sessionTokens(HttpRequest request) sync* {
    for (final cookie in request.cookies) {
      final classroomHost = (request.headers.host ?? '').endsWith(
        '.klassen.benconnect.cyou',
      );
      if (classroomHost && cookie.name != '__Host-benconnect-classroom')
        continue;
      if (!classroomHost &&
          cookie.name != '__Secure-better-auth.session_token' &&
          cookie.name != 'better-auth.session_token')
        continue;
      String encoded;
      try {
        encoded = Uri.decodeComponent(cookie.value);
      } on ArgumentError {
        continue;
      }
      final dot = encoded.lastIndexOf('.');
      if (dot < 1) continue;
      final token = encoded.substring(0, dot);
      final signature = encoded.substring(dot + 1);
      final expected = base64.encode(
        Hmac(sha256, utf8.encode(authSecret)).convert(utf8.encode(token)).bytes,
      );
      if (_constantTimeEqual(signature, expected)) yield token;
    }
  }

  String? sessionToken(HttpRequest request) =>
      sessionTokens(request).firstOrNull;

  Future<UserAccount?> currentUser(HttpRequest request) async {
    final token = sessionToken(request);
    if (token == null) return null;
    return userForToken(token);
  }

  Future<UserAccount?> userForToken(String token) async {
    if (token.isEmpty || token.length > 128) return null;
    final result = await rows(
      '''
      SELECT u.id, u.name, u.email, u."isAdmin"
      FROM "Session" s JOIN "User" u ON u.id = s."userId"
      WHERE s.token = @token AND s."expiresAt" > now() AND u."emailVerified" = true
      LIMIT 1
    ''',
      {'token': token},
    );
    if (result.isEmpty) return null;
    final user = result.first;
    return (
      id: user['id'] as String,
      name: user['name'] as String,
      email: user['email'] as String,
      isAdmin: user['isAdmin'] as bool,
    );
  }

  String nativeTokenDigest(String token) =>
      'native:${sha256.convert(utf8.encode(token))}';

  Future<UserAccount?> userForNativeToken(String token) =>
      userForToken(nativeTokenDigest(token));

  Future<UserAccount?> signIn(
    String email,
    String password,
    HttpResponse response,
  ) async {
    final session = await createAppSession(email, password);
    if (session == null) return null;
    setSessionCookie(response, session.token);
    return session.user;
  }

  Future<({UserAccount user, String token})?> createAppSession(
    String email,
    String password, {
    String? userAgent,
    bool native = false,
  }) async {
    final result = await rows(
      '''
      SELECT u.id, u.name, u.email, u."isAdmin", a.password
      FROM "User" u JOIN "Account" a ON a."userId" = u.id AND a."providerId" = 'credential'
      WHERE lower(u.email) = lower(@email) AND u."emailVerified" = true LIMIT 1
    ''',
      {'email': email.trim()},
    );
    if (result.isEmpty || result.first['password'] is! String) return null;
    final hash = result.first['password'] as String;
    final matches = await _verifyPasswordAsync(password, hash);
    if (!matches) return null;
    final user = result.first;
    final token = _randomToken(32);
    await rows(
      '''
      INSERT INTO "Session" (id, token, "expiresAt", "createdAt", "updatedAt", "userId", "userAgent")
      VALUES (@id, @token, now() + interval '7 days', now(), now(), @userId, @userAgent)
    ''',
      {
        'id': _uuid(),
        'token': native ? nativeTokenDigest(token) : token,
        'userId': user['id'],
        'userAgent': userAgent == null
            ? null
            : userAgent.substring(
                0,
                userAgent.length > 256 ? 256 : userAgent.length,
              ),
      },
    );
    return (
      user: (
        id: user['id'] as String,
        name: user['name'] as String,
        email: user['email'] as String,
        isAdmin: user['isAdmin'] as bool,
      ),
      token: token,
    );
  }

  Future<void> revokeNativeToken(String token) => rows(
    'DELETE FROM "Session" WHERE token = @token',
    {'token': nativeTokenDigest(token)},
  ).then((_) {});

  Future<String?> sessionIdForNativeToken(String token) async {
    final result = await rows(
      'SELECT id FROM "Session" WHERE token = @token AND "expiresAt" > now() LIMIT 1',
      {'token': nativeTokenDigest(token)},
    );
    return result.isEmpty ? null : result.first['id'] as String;
  }

  Future<String> beginRegistration(
    Map<String, String> fields,
    bool en,
    MailService mail,
  ) async {
    final name = (fields['name'] ?? '').trim();
    final email = (fields['email'] ?? '').trim().toLowerCase();
    if (name.length < 2 || name.length > 60 || !_validEmail(email))
      return 'invalid';
    final users = await rows(
      'SELECT id, "emailVerified" FROM "User" WHERE email = @email LIMIT 1',
      {'email': email},
    );
    if (users.isNotEmpty && users.first['emailVerified'] == true) return 'sent';
    if (users.isEmpty) {
      await rows(
        '''
        INSERT INTO "User" (id, name, email, "emailVerified", "isAdmin", "createdAt", "updatedAt")
        VALUES (@id, @name, @email, false, false, now(), now()) ON CONFLICT (email) DO NOTHING
      ''',
        {'id': _uuid(), 'name': name, 'email': email},
      );
    }
    final identifier = 'dart-register:$email';
    final previous = await rows(
      '''
      SELECT "createdAt" FROM "Verification" WHERE identifier = @identifier
      ORDER BY "createdAt" DESC LIMIT 1
    ''',
      {'identifier': identifier},
    );
    if (previous.isNotEmpty &&
        DateTime.now().difference(previous.first['createdAt'] as DateTime) <
            const Duration(minutes: 1))
      return 'sent';
    final random = Random.secure();
    final code = random.nextInt(1000000).toString().padLeft(6, '0');
    final digest = _hmac('register:$email:$code');
    await pool.runTx((tx) async {
      await tx.execute(
        Sql.named('DELETE FROM "Verification" WHERE identifier = @identifier'),
        parameters: {'identifier': identifier},
      );
      await tx.execute(
        Sql.named('''
        INSERT INTO "Verification" (id, identifier, value, "expiresAt", "createdAt", "updatedAt")
        VALUES (@id, @identifier, @value, now() + interval '5 minutes', now(), now())
      '''),
        parameters: {
          'id': _uuid(),
          'identifier': identifier,
          'value': jsonEncode({'hash': digest, 'attempts': 0}),
        },
      );
    });
    await mail.sendText(
      email,
      en
          ? 'BenConnect – Verify your email address'
          : 'BenConnect – E-Mail-Adresse bestätigen',
      en
          ? 'Your code is: $code\nIt expires in five minutes.'
          : 'Dein Code lautet: $code\nEr ist fünf Minuten gültig.',
    );
    return 'sent';
  }

  Future<String> finishRegistration(Map<String, String> fields) async {
    final email = (fields['email'] ?? '').trim().toLowerCase();
    final code = (fields['otp'] ?? '').trim();
    final password = fields['password'] ?? '';
    if (!_validEmail(email) ||
        !RegExp(r'^\d{6}$').hasMatch(code) ||
        password.length < 12 ||
        password.length > 128)
      return 'invalid';
    final encoded = await _hashPasswordAsync(password);
    final identifier = 'dart-register:$email';
    return pool.runTx((tx) async {
      final found = await tx.execute(
        Sql.named('''
        SELECT id, value FROM "Verification" WHERE identifier = @identifier AND "expiresAt" > now()
        ORDER BY "createdAt" DESC LIMIT 1 FOR UPDATE
      '''),
        parameters: {'identifier': identifier},
      );
      if (found.isEmpty) return 'invalid';
      final row = found.first.toColumnMap();
      final value = jsonDecode(row['value'] as String) as Map<String, dynamic>;
      final attempts = value['attempts'] as int? ?? 0;
      if (attempts >= 3 ||
          !_constantTimeEqual(
            value['hash'] as String,
            _hmac('register:$email:$code'),
          )) {
        if (attempts >= 2) {
          await tx.execute(
            Sql.named('DELETE FROM "Verification" WHERE id = @id'),
            parameters: {'id': row['id']},
          );
        } else {
          await tx.execute(
            Sql.named(
              'UPDATE "Verification" SET value = @value WHERE id = @id',
            ),
            parameters: {
              'id': row['id'],
              'value': jsonEncode({
                'hash': value['hash'],
                'attempts': attempts + 1,
              }),
            },
          );
        }
        return 'invalid';
      }
      final users = await tx.execute(
        Sql.named('''
        SELECT id, "emailVerified" FROM "User" WHERE email = @email FOR UPDATE
      '''),
        parameters: {'email': email},
      );
      if (users.isEmpty || users.first.toColumnMap()['emailVerified'] == true)
        return 'invalid';
      final userId = users.first.toColumnMap()['id'] as String;
      await tx.execute(
        Sql.named('''
        INSERT INTO "Account" (id, "accountId", "providerId", "userId", password, "createdAt", "updatedAt")
        VALUES (@id, @userId, 'credential', @userId, @password, now(), now())
        ON CONFLICT ("providerId", "accountId") DO UPDATE SET password = EXCLUDED.password, "updatedAt" = now()
      '''),
        parameters: {'id': _uuid(), 'userId': userId, 'password': encoded},
      );
      await tx.execute(
        Sql.named('''
        UPDATE "User" SET "emailVerified" = true, "updatedAt" = now() WHERE id = @userId
      '''),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "Verification" WHERE identifier = @identifier'),
        parameters: {'identifier': identifier},
      );
      return 'verified';
    });
  }

  Future<String> requestPasswordReset(
    String emailInput,
    bool en,
    MailService mail,
    String origin,
  ) async {
    final email = emailInput.trim().toLowerCase();
    if (!_validEmail(email)) return 'invalid';
    final account = await rows(
      '''
      SELECT u.id FROM "User" u JOIN "Account" a ON a."userId" = u.id AND a."providerId" = 'credential'
      WHERE u.email = @email AND u."emailVerified" = true LIMIT 1
    ''',
      {'email': email},
    );
    if (account.isEmpty) return 'sent';
    final identifier = 'dart-reset:$email';
    final previous = await rows(
      '''
      SELECT "createdAt" FROM "Verification" WHERE identifier = @identifier
      ORDER BY "createdAt" DESC LIMIT 1
    ''',
      {'identifier': identifier},
    );
    if (previous.isNotEmpty &&
        DateTime.now().difference(previous.first['createdAt'] as DateTime) <
            const Duration(minutes: 1))
      return 'sent';
    final token = _randomToken(32);
    await pool.runTx((tx) async {
      await tx.execute(
        Sql.named('DELETE FROM "Verification" WHERE identifier = @identifier'),
        parameters: {'identifier': identifier},
      );
      await tx.execute(
        Sql.named('''
        INSERT INTO "Verification" (id, identifier, value, "expiresAt", "createdAt", "updatedAt")
        VALUES (@id, @identifier, @value, now() + interval '15 minutes', now(), now())
      '''),
        parameters: {
          'id': _uuid(),
          'identifier': identifier,
          'value': _hmac('reset:$email:$token'),
        },
      );
    });
    final link =
        '$origin/reset-password?email=${Uri.encodeQueryComponent(email)}&token=${Uri.encodeQueryComponent(token)}';
    await mail.sendText(
      email,
      en
          ? 'BenConnect – Reset your password'
          : 'BenConnect – Passwort zurücksetzen',
      en ? 'Set a new password: $link' : 'Neues Passwort festlegen: $link',
    );
    return 'sent';
  }

  Future<String> resetPassword(Map<String, String> fields) async {
    final email = (fields['email'] ?? '').trim().toLowerCase();
    final token = fields['token'] ?? '';
    final password = fields['password'] ?? '';
    if (!_validEmail(email) ||
        token.length < 32 ||
        token.length > 128 ||
        password.length < 12 ||
        password.length > 128)
      return 'invalid';
    final encoded = await _hashPasswordAsync(password);
    final identifier = 'dart-reset:$email';
    return pool.runTx((tx) async {
      final found = await tx.execute(
        Sql.named('''
        SELECT id, value FROM "Verification" WHERE identifier = @identifier AND "expiresAt" > now()
        ORDER BY "createdAt" DESC LIMIT 1 FOR UPDATE
      '''),
        parameters: {'identifier': identifier},
      );
      if (found.isEmpty ||
          !_constantTimeEqual(
            found.first.toColumnMap()['value'] as String,
            _hmac('reset:$email:$token'),
          ))
        return 'invalid';
      final account = await tx.execute(
        Sql.named('''
        SELECT a.id, u.id AS "userId" FROM "User" u JOIN "Account" a
          ON a."userId" = u.id AND a."providerId" = 'credential'
        WHERE u.email = @email AND u."emailVerified" = true FOR UPDATE OF a
      '''),
        parameters: {'email': email},
      );
      if (account.isEmpty) return 'invalid';
      final userId = account.first.toColumnMap()['userId'] as String;
      await tx.execute(
        Sql.named('''
        UPDATE "Account" SET password = @password, "updatedAt" = now() WHERE id = @id
      '''),
        parameters: {
          'password': encoded,
          'id': account.first.toColumnMap()['id'],
        },
      );
      await tx.execute(
        Sql.named('DELETE FROM "Session" WHERE "userId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "Verification" WHERE identifier = @identifier'),
        parameters: {'identifier': identifier},
      );
      return 'saved';
    });
  }

  String _hmac(String value) => base64.encode(
    Hmac(sha256, utf8.encode(authSecret)).convert(utf8.encode(value)).bytes,
  );

  Future<void> signOut(HttpRequest request) async {
    for (final token in sessionTokens(request).toSet()) {
      await rows('DELETE FROM "Session" WHERE token = @token', {
        'token': token,
      });
    }
    _expireSessionCookie(
      request.response,
      '__Secure-better-auth.session_token',
    );
    _expireSessionCookie(request.response, 'better-auth.session_token');
    _expireSessionCookie(request.response, '__Host-benconnect-classroom');
  }

  void _expireSessionCookie(HttpResponse response, String name) {
    response.cookies.add(
      Cookie(name, '')
        ..path = '/'
        ..httpOnly = true
        ..secure = name.startsWith('__Secure-') || name.startsWith('__Host-')
        ..sameSite = SameSite.lax
        ..maxAge = 0,
    );
  }

  void setSessionCookie(HttpResponse response, String token) {
    final secure =
        Platform.environment['APP_ORIGIN']?.startsWith('https://') ?? false;
    _expireSessionCookie(
      response,
      secure
          ? 'better-auth.session_token'
          : '__Secure-better-auth.session_token',
    );
    final signature = base64.encode(
      Hmac(sha256, utf8.encode(authSecret)).convert(utf8.encode(token)).bytes,
    );
    response.cookies.add(
      Cookie(
          secure
              ? '__Secure-better-auth.session_token'
              : 'better-auth.session_token',
          Uri.encodeComponent('$token.$signature'),
        )
        ..path = '/'
        ..httpOnly = true
        ..secure = secure
        ..sameSite = SameSite.lax
        ..maxAge = 7 * 24 * 60 * 60,
    );
  }

  Future<List<Map<String, dynamic>>> dashboardGroups(String userId) => rows(
    '''
    SELECT g.name FROM "GroupMember" gm JOIN "LearningGroup" g ON g.id = gm."groupId"
    WHERE gm."userId" = @userId AND (g."schoolId" IS NULL OR EXISTS (
      SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = g."schoolId" AND sm."userId" = @userId))
    ORDER BY gm."groupId" ASC LIMIT 10
  ''',
    {'userId': userId},
  );

  Future<String?> currentSessionId(HttpRequest request) async {
    final token = sessionToken(request);
    if (token == null) return null;
    final result = await rows(
      '''
      SELECT id FROM "Session" WHERE token = @token AND "expiresAt" > now() LIMIT 1
    ''',
      {'token': token},
    );
    return result.isEmpty ? null : result.first['id'] as String;
  }

  Future<List<Map<String, dynamic>>> sessions(String userId) => rows(
    '''
    SELECT id, "userAgent", "createdAt",
      to_char("createdAt" AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "createdLocal"
    FROM "Session" WHERE "userId" = @userId AND "expiresAt" > now()
    ORDER BY "createdAt" DESC
  ''',
    {'userId': userId},
  );

  /// Datenexport nach DSGVO Art. 20: enthält nur Daten des angefragten Kontos.
  /// Passwort-Hashes, Sitzungs-Token und Sicherheitsgeheimnisse werden nicht exportiert.
  Future<Map<String, dynamic>> exportUserData(String userId) async {
    final account = await rows(
      '''
      SELECT id, name, email, "emailVerified", "createdAt"
      FROM "User" WHERE id = @userId
    ''',
      {'userId': userId},
    );
    final sessionRows = await rows(
      '''
      SELECT "createdAt", "expiresAt" FROM "Session"
      WHERE "userId" = @userId ORDER BY "createdAt" DESC LIMIT 200
    ''',
      {'userId': userId},
    );
    final groups = await rows(
      '''
      SELECT g.name, gm.owner
      FROM "GroupMember" gm JOIN "LearningGroup" g ON g.id = gm."groupId"
      WHERE gm."userId" = @userId ORDER BY g.name LIMIT 500
    ''',
      {'userId': userId},
    );
    final bookingRows = await rows(
      '''
      SELECT number, "roomName", start, "end", status, "createdAt" FROM "RoomBooking"
      WHERE "userId" = @userId ORDER BY start DESC LIMIT 1000
    ''',
      {'userId': userId},
    );
    return {
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'account': account.isEmpty ? null : account.first,
      'sessions': sessionRows,
      'studyGroups': groups,
      'roomBookings': bookingRows,
    };
  }

  Future<String> changeDisplayName(String userId, String name) async {
    final value = name.trim();
    if (value.length < 2 || value.length > 100) return 'invalid';
    await rows(
      'UPDATE "User" SET name = @name, "updatedAt" = now() WHERE id = @userId',
      {'name': value, 'userId': userId},
    );
    return 'saved';
  }

  /// Anonymisiert ein Konto nach Passwortbestätigung. Name und E-Mail werden ersetzt,
  /// Anmeldedaten, Sitzungen, Gruppen- und Klassenmitgliedschaften werden entfernt.
  /// Von der Person verfasste Inhalte (Nachrichten, Abgaben, Anträge) bleiben erhalten
  /// und erscheinen künftig unter „Gelöschtes Konto“.
  Future<String> anonymizeAccount(String userId, String password) async {
    if (password.isEmpty || password.length > 128) return 'invalid';
    final result = await rows(
      '''
      SELECT password FROM "Account" WHERE "userId" = @userId AND "providerId" = 'credential' LIMIT 1
    ''',
      {'userId': userId},
    );
    if (result.isEmpty || result.first['password'] is! String) return 'invalid';
    if (!await _verifyPasswordAsync(
      password,
      result.first['password'] as String,
    ))
      return 'invalid';
    final email = await rows('SELECT email FROM "User" WHERE id = @userId', {
      'userId': userId,
    });
    if (email.isEmpty) return 'invalid';
    final oldEmail = email.first['email'] as String;
    // Konten mit fortbestehender Verantwortung werden nicht stillschweigend entfernt.
    final teaching = await rows(
      'SELECT 1 FROM "SchoolClass" WHERE "teacherId" = @userId LIMIT 1',
      {'userId': userId},
    );
    if (teaching.isNotEmpty) return 'teaching';
    final lastAdmin = await rows(
      '''
      SELECT 1 FROM "SchoolMember" me
      WHERE me."userId" = @userId AND me.role = 'ADMIN' AND NOT EXISTS (
        SELECT 1 FROM "SchoolMember" other
        WHERE other."schoolId" = me."schoolId" AND other."userId" <> @userId AND other.role = 'ADMIN')
      UNION ALL
      SELECT 1 FROM "User" u WHERE u.id = @userId AND u."isAdmin" = true AND NOT EXISTS (
        SELECT 1 FROM "User" other WHERE other."isAdmin" = true AND other.id <> @userId)
      LIMIT 1
    ''',
      {'userId': userId},
    );
    if (lastAdmin.isNotEmpty) return 'last_admin';
    await pool.runTx((tx) async {
      await tx.execute(
        Sql.named('DELETE FROM "Session" WHERE "userId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "Account" WHERE "userId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "GroupMember" WHERE "userId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "GroupInvitation" WHERE "inviteeId" = @userId OR "inviterId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('''
        UPDATE "GroupInviteLink" SET "revokedAt" = now()
        WHERE "creatorId" = @userId AND "usedAt" IS NULL AND "revokedAt" IS NULL
      '''),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "ClassroomMember" WHERE "userId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "SchoolClassMember" WHERE "userId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "SchoolMember" WHERE "userId" = @userId'),
        parameters: {'userId': userId},
      );
      await tx.execute(
        Sql.named('DELETE FROM "Verification" WHERE identifier = @email'),
        parameters: {'email': oldEmail},
      );
      await tx.execute(
        Sql.named('''
        UPDATE "User" SET name = 'Gelöschtes Konto',
          email = 'geloescht-' || id || '@anonymisiert.invalid',
          "emailVerified" = false, image = NULL, "isAdmin" = false, "updatedAt" = now()
        WHERE id = @userId
      '''),
        parameters: {'userId': userId},
      );
    });
    return 'deleted';
  }

  Future<String> changePassword(
    String userId,
    String? currentSessionId,
    String current,
    String next,
  ) async {
    if (next.length < 12 ||
        next.length > 128 ||
        current.length > 128 ||
        currentSessionId == null)
      return 'invalid';
    final result = await rows(
      '''
      SELECT password FROM "Account" WHERE "userId" = @userId AND "providerId" = 'credential' LIMIT 1
    ''',
      {'userId': userId},
    );
    if (result.isEmpty || result.first['password'] is! String) return 'invalid';
    final hash = result.first['password'] as String;
    if (!await _verifyPasswordAsync(current, hash)) return 'invalid';
    final nextHash = await _hashPasswordAsync(next);
    await pool.runTx((tx) async {
      await tx.execute(
        Sql.named('''
        UPDATE "Account" SET password = @password, "updatedAt" = now()
        WHERE "userId" = @userId AND "providerId" = 'credential'
      '''),
        parameters: {'password': nextHash, 'userId': userId},
      );
      await tx.execute(
        Sql.named('''
        DELETE FROM "Session" WHERE "userId" = @userId AND id <> @currentSessionId
      '''),
        parameters: {'userId': userId, 'currentSessionId': currentSessionId},
      );
    });
    return 'saved';
  }

  Future<void> revokeDevice(
    String userId,
    String currentSessionId,
    String id,
  ) async {
    if (id.isEmpty || id.length > 128 || id == currentSessionId) return;
    await rows(
      '''
      DELETE FROM "Session" WHERE id = @id AND "userId" = @userId
    ''',
      {'id': id, 'userId': userId},
    );
  }

  Future<List<Map<String, dynamic>>> schoolMemberships(String userId) => rows(
    '''
    SELECT s.id, s.name, cast(sm.role as text) AS role
    FROM "SchoolMember" sm JOIN "School" s ON s.id = sm."schoolId"
    WHERE sm."userId" = @userId ORDER BY s.name ASC
  ''',
    {'userId': userId},
  );

  Future<Map<String, dynamic>?> schoolDetail(
    String userId,
    String schoolId,
  ) async {
    if (!_isUuid(schoolId)) return null;
    final result = await rows(
      '''
      SELECT s.id, s.name, cast(sm.role as text) AS role
      FROM "SchoolMember" sm JOIN "School" s ON s.id = sm."schoolId"
      WHERE sm."userId" = @userId AND sm."schoolId" = @schoolId LIMIT 1
    ''',
      {'userId': userId, 'schoolId': schoolId},
    );
    return result.isEmpty ? null : result.first;
  }

  Future<List<Map<String, dynamic>>> schoolGroups(
    String userId,
    String schoolId,
  ) => rows(
    '''
    SELECT g.id, g.name, g.description, g.subject, g.capacity,
      (SELECT count(*)::int FROM "GroupMember" count_member WHERE count_member."groupId" = g.id) AS members,
      EXISTS (SELECT 1 FROM "GroupMember" gm WHERE gm."groupId" = g.id AND gm."userId" = @userId) AS joined
    FROM "LearningGroup" g
    WHERE g."schoolId" = @schoolId AND EXISTS (SELECT 1 FROM "SchoolMember" sm
      WHERE sm."schoolId" = g."schoolId" AND sm."userId" = @userId)
    ORDER BY g."createdAt" DESC, g.id DESC
  ''',
    {'userId': userId, 'schoolId': schoolId},
  );

  Future<List<Map<String, dynamic>>> schoolMembers(
    String userId,
    String schoolId,
  ) => rows(
    '''
    SELECT u.id, u.name, u."emailVerified", cast(sm.role as text) AS role
    FROM "SchoolMember" sm JOIN "User" u ON u.id = sm."userId"
    WHERE sm."schoolId" = @schoolId AND EXISTS (SELECT 1 FROM "SchoolMember" admin
      WHERE admin."schoolId" = sm."schoolId" AND admin."userId" = @userId AND admin.role = 'ADMIN')
    ORDER BY u.name ASC
  ''',
    {'userId': userId, 'schoolId': schoolId},
  );

  Future<String> changeSchoolGroupMembership(
    String userId,
    String schoolId,
    String groupId,
    bool join,
  ) async {
    if (!_isUuid(schoolId) || !_isUuid(groupId)) return 'invalid';
    return pool.runTx((tx) async {
      await tx.execute(
        Sql.named('SELECT id FROM "School" WHERE id = @schoolId FOR UPDATE'),
        parameters: {'schoolId': schoolId},
      );
      final membership = await tx.execute(
        Sql.named('''
        SELECT "userId" FROM "SchoolMember" WHERE "schoolId" = @schoolId AND "userId" = @userId
      '''),
        parameters: {'schoolId': schoolId, 'userId': userId},
      );
      if (membership.isEmpty) return 'missing';
      final groups = await tx.execute(
        Sql.named('''
        SELECT capacity FROM "LearningGroup" WHERE id = @groupId AND "schoolId" = @schoolId FOR UPDATE
      '''),
        parameters: {'groupId': groupId, 'schoolId': schoolId},
      );
      if (groups.isEmpty) return 'missing';
      final joined = await tx.execute(
        Sql.named('''
        SELECT "userId" FROM "GroupMember" WHERE "groupId" = @groupId AND "userId" = @userId
      '''),
        parameters: {'groupId': groupId, 'userId': userId},
      );
      if (join && joined.isEmpty) {
        final count = await tx.execute(
          Sql.named('''
          SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @groupId
        '''),
          parameters: {'groupId': groupId},
        );
        if ((count.first.toColumnMap()['members'] as int) >=
            (groups.first.toColumnMap()['capacity'] as int))
          return 'full';
        await tx.execute(
          Sql.named('''
          INSERT INTO "GroupMember" ("groupId", "userId", owner) VALUES (@groupId, @userId, false)
        '''),
          parameters: {'groupId': groupId, 'userId': userId},
        );
      } else if (!join && joined.isNotEmpty) {
        await tx.execute(
          Sql.named('''
          DELETE FROM "GroupMember" WHERE "groupId" = @groupId AND "userId" = @userId
        '''),
          parameters: {'groupId': groupId, 'userId': userId},
        );
      }
      return 'saved';
    });
  }

  Future<String> manageSchool(String userId, Map<String, String> fields) async {
    final schoolId = fields['schoolId'] ?? '';
    final intent = fields['intent'] ?? '';
    if (!_isUuid(schoolId)) return 'invalid';
    return pool.runTx((tx) async {
      await tx.execute(
        Sql.named('SELECT id FROM "School" WHERE id = @schoolId FOR UPDATE'),
        parameters: {'schoolId': schoolId},
      );
      final actor = await tx.execute(
        Sql.named('''
        SELECT "userId" FROM "SchoolMember" WHERE "schoolId" = @schoolId
          AND "userId" = @userId AND role = 'ADMIN'
      '''),
        parameters: {'schoolId': schoolId, 'userId': userId},
      );
      if (actor.isEmpty) return 'missing';
      if (intent == 'rename') {
        final name = (fields['name'] ?? '').trim();
        if (name.length < 2 || name.length > 120) return 'invalid';
        await tx.execute(
          Sql.named('UPDATE "School" SET name = @name WHERE id = @schoolId'),
          parameters: {'name': name, 'schoolId': schoolId},
        );
        return 'saved';
      }
      if (intent == 'addMember') {
        final email = (fields['email'] ?? '').trim().toLowerCase();
        if (!_validEmail(email)) return 'invalid';
        final member = await tx.execute(
          Sql.named('''
          SELECT id FROM "User" WHERE email = @email AND "emailVerified" = true LIMIT 1
        '''),
          parameters: {'email': email},
        );
        if (member.isEmpty) return 'account';
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolMember" ("schoolId", "userId", role)
          VALUES (@schoolId, @memberId, 'MEMBER') ON CONFLICT ("schoolId", "userId") DO NOTHING
        '''),
          parameters: {
            'schoolId': schoolId,
            'memberId': member.first.toColumnMap()['id'],
          },
        );
        return 'saved';
      }
      if (intent == 'grantTeacher' ||
          intent == 'revokeTeacher' ||
          intent == 'removeMember') {
        final memberId = fields['userId'] ?? '';
        if (memberId.isEmpty || memberId.length > 128) return 'invalid';
        if (intent == 'revokeTeacher') {
          final classes = await tx.execute(
            Sql.named('''
            SELECT id FROM "SchoolClass" WHERE "schoolId" = @schoolId AND "teacherId" = @memberId LIMIT 1
          '''),
            parameters: {'schoolId': schoolId, 'memberId': memberId},
          );
          if (classes.isNotEmpty) return 'teacherHasClasses';
        }
        if (intent == 'removeMember') {
          final deleted = await tx.execute(
            Sql.named('''
            DELETE FROM "SchoolMember" WHERE "schoolId" = @schoolId AND "userId" = @memberId
              AND role = 'MEMBER' RETURNING "userId"
          '''),
            parameters: {'schoolId': schoolId, 'memberId': memberId},
          );
          if (deleted.isEmpty) return 'missing';
          await tx.execute(
            Sql.named('''
            DELETE FROM "GroupMember" gm USING "LearningGroup" g
            WHERE gm."groupId" = g.id AND g."schoolId" = @schoolId AND gm."userId" = @memberId
          '''),
            parameters: {'schoolId': schoolId, 'memberId': memberId},
          );
          return 'saved';
        }
        final changed = await tx.execute(
          Sql.named('''
          UPDATE "SchoolMember" sm SET role =
            CASE WHEN cast(@grant as boolean) THEN 'TEACHER'::"SchoolRole" ELSE 'MEMBER'::"SchoolRole" END
          FROM "User" u WHERE sm."schoolId" = @schoolId AND sm."userId" = @memberId
            AND u.id = sm."userId" AND u."emailVerified" = true AND
            sm.role = CASE WHEN cast(@grant as boolean) THEN 'MEMBER'::"SchoolRole" ELSE 'TEACHER'::"SchoolRole" END
          RETURNING sm."userId"
        '''),
          parameters: {
            'grant': intent == 'grantTeacher',
            'schoolId': schoolId,
            'memberId': memberId,
          },
        );
        return changed.isEmpty ? 'missing' : 'saved';
      }
      if (intent == 'createGroup' || intent == 'editGroup') {
        final name = (fields['name'] ?? '').trim();
        final subject = (fields['subject'] ?? '').trim();
        final description = (fields['description'] ?? '').trim();
        final capacity = int.tryParse(fields['capacity'] ?? '');
        if (name.length < 3 ||
            name.length > 80 ||
            subject.length < 2 ||
            subject.length > 60 ||
            description.length < 10 ||
            description.length > 1000 ||
            capacity == null ||
            capacity < 2 ||
            capacity > 50)
          return 'invalid';
        if (intent == 'createGroup') {
          await tx.execute(
            Sql.named('''
            INSERT INTO "LearningGroup" (id, name, description, subject, capacity, "createdAt", "schoolId")
            VALUES (@id, @name, @description, @subject, @capacity, now(), @schoolId)
          '''),
            parameters: {
              'id': _uuid(),
              'name': name,
              'description': description,
              'subject': subject,
              'capacity': capacity,
              'schoolId': schoolId,
            },
          );
        } else {
          final groupId = fields['groupId'] ?? '';
          if (!_isUuid(groupId)) return 'invalid';
          final group = await tx.execute(
            Sql.named('''
            SELECT id FROM "LearningGroup" WHERE id = @groupId AND "schoolId" = @schoolId FOR UPDATE
          '''),
            parameters: {'groupId': groupId, 'schoolId': schoolId},
          );
          if (group.isEmpty) return 'missing';
          final count = await tx.execute(
            Sql.named('''
            SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @groupId
          '''),
            parameters: {'groupId': groupId},
          );
          if (capacity < (count.first.toColumnMap()['members'] as int))
            return 'capacity';
          await tx.execute(
            Sql.named('''
            UPDATE "LearningGroup" SET name = @name, description = @description,
              subject = @subject, capacity = @capacity WHERE id = @groupId
          '''),
            parameters: {
              'groupId': groupId,
              'name': name,
              'description': description,
              'subject': subject,
              'capacity': capacity,
            },
          );
        }
        return 'saved';
      }
      if (intent == 'deleteGroup') {
        final groupId = fields['groupId'] ?? '';
        if (!_isUuid(groupId)) return 'invalid';
        final changed = await tx.execute(
          Sql.named('''
          DELETE FROM "LearningGroup" WHERE id = @groupId AND "schoolId" = @schoolId RETURNING id
        '''),
          parameters: {'groupId': groupId, 'schoolId': schoolId},
        );
        return changed.isEmpty ? 'missing' : 'saved';
      }
      return 'invalid';
    });
  }

  Future<List<Map<String, dynamic>>> schoolClasses(
    String userId,
    String schoolId,
    String role,
  ) => rows(
    '''
    SELECT c.id, c.name, c."teacherId", teacher.name AS "teacherName"
    FROM "SchoolClass" c JOIN "User" teacher ON teacher.id = c."teacherId"
    WHERE c."schoolId" = @schoolId AND EXISTS (SELECT 1 FROM "SchoolMember" sm
      WHERE sm."schoolId" = c."schoolId" AND sm."userId" = @userId)
      AND (cast(@admin as boolean) = true OR c."teacherId" = @userId OR EXISTS
        (SELECT 1 FROM "SchoolClassMember" cm WHERE cm."classId" = c.id AND cm."userId" = @userId))
    ORDER BY c.name ASC, c.id ASC
  ''',
    {'schoolId': schoolId, 'userId': userId, 'admin': role == 'ADMIN'},
  );

  Future<List<Map<String, dynamic>>> schoolClassRoster(
    String userId,
    String schoolId,
  ) => rows(
    '''
    SELECT cm."classId", cm."userId", u.name, u."emailVerified"
    FROM "SchoolClassMember" cm JOIN "SchoolClass" c ON c.id = cm."classId"
      JOIN "User" u ON u.id = cm."userId"
    WHERE cm."schoolId" = @schoolId AND EXISTS (SELECT 1 FROM "SchoolMember" actor
      WHERE actor."schoolId" = cm."schoolId" AND actor."userId" = @userId AND
        (actor.role = 'ADMIN' OR (actor.role = 'TEACHER' AND c."teacherId" = @userId)))
    ORDER BY u.name ASC
  ''',
    {'schoolId': schoolId, 'userId': userId},
  );

  Future<List<Map<String, dynamic>>> schoolTeachers(
    String userId,
    String schoolId,
  ) => rows(
    '''
    SELECT sm."userId", u.name FROM "SchoolMember" sm JOIN "User" u ON u.id = sm."userId"
    WHERE sm."schoolId" = @schoolId AND sm.role IN ('ADMIN', 'TEACHER')
      AND u."emailVerified" = true AND EXISTS (SELECT 1 FROM "SchoolMember" actor
        WHERE actor."schoolId" = sm."schoolId" AND actor."userId" = @userId AND actor.role = 'ADMIN')
    ORDER BY u.name ASC
  ''',
    {'schoolId': schoolId, 'userId': userId},
  );

  Future<String> manageClass(
    String userId,
    Map<String, String> fields,
    bool allowNewAccounts,
  ) async {
    final schoolId = fields['schoolId'] ?? '';
    final classId = fields['classId'] ?? '';
    final intent = fields['intent'] ?? '';
    if (!_isUuid(schoolId) || (intent != 'createClass' && !_isUuid(classId)))
      return 'invalid';
    return pool.runTx((tx) async {
      await tx.execute(
        Sql.named('SELECT id FROM "School" WHERE id = @schoolId FOR UPDATE'),
        parameters: {'schoolId': schoolId},
      );
      final actors = await tx.execute(
        Sql.named('''
        SELECT cast(role as text) AS role FROM "SchoolMember"
        WHERE "schoolId" = @schoolId AND "userId" = @userId AND role IN ('ADMIN', 'TEACHER')
      '''),
        parameters: {'schoolId': schoolId, 'userId': userId},
      );
      if (actors.isEmpty) return 'missing';
      final admin = actors.first.toColumnMap()['role'] == 'ADMIN';
      if (intent == 'createClass') {
        final name = (fields['name'] ?? '').trim();
        if (name.length < 2 || name.length > 80) return 'invalid';
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolClass" (id, "schoolId", "teacherId", name)
          VALUES (@id, @schoolId, @teacherId, @name)
        '''),
          parameters: {
            'id': _uuid(),
            'schoolId': schoolId,
            'teacherId': userId,
            'name': name,
          },
        );
        return 'saved';
      }
      final targets = await tx.execute(
        Sql.named('''
        SELECT id FROM "SchoolClass" WHERE id = @classId AND "schoolId" = @schoolId
          AND (cast(@admin as boolean) = true OR "teacherId" = @userId) FOR UPDATE
      '''),
        parameters: {
          'classId': classId,
          'schoolId': schoolId,
          'admin': admin,
          'userId': userId,
        },
      );
      if (targets.isEmpty) return 'missing';
      if (intent == 'rename') {
        final name = (fields['name'] ?? '').trim();
        if (name.length < 2 || name.length > 80) return 'invalid';
        await tx.execute(
          Sql.named(
            'UPDATE "SchoolClass" SET name = @name WHERE id = @classId',
          ),
          parameters: {'name': name, 'classId': classId},
        );
        return 'saved';
      }
      if (intent == 'addMember') {
        final email = (fields['email'] ?? '').trim().toLowerCase();
        if (!_validEmail(email)) return 'invalid';
        final members = await tx.execute(
          Sql.named('''
          SELECT sm."userId" FROM "SchoolMember" sm JOIN "User" u ON u.id = sm."userId"
          WHERE sm."schoolId" = @schoolId AND sm.role = 'MEMBER' AND u.email = @email LIMIT 1
        '''),
          parameters: {'schoolId': schoolId, 'email': email},
        );
        if (members.isEmpty) return 'memberMissing';
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolClassMember" ("schoolId", "classId", "userId")
          VALUES (@schoolId, @classId, @memberId) ON CONFLICT DO NOTHING
        '''),
          parameters: {
            'schoolId': schoolId,
            'classId': classId,
            'memberId': members.first.toColumnMap()['userId'],
          },
        );
        return 'saved';
      }
      if (intent == 'createAccount') {
        if (!allowNewAccounts) return 'registrationClosed';
        final name = (fields['name'] ?? '').trim();
        final email = (fields['email'] ?? '').trim().toLowerCase();
        if (name.length < 2 || name.length > 60 || !_validEmail(email))
          return 'invalid';
        final newId = _uuid();
        final created = await tx.execute(
          Sql.named('''
          INSERT INTO "User" (id, name, email, "emailVerified", "isAdmin", "createdAt", "updatedAt")
          VALUES (@id, @name, @email, false, false, now(), now())
          ON CONFLICT (email) DO NOTHING RETURNING id
        '''),
          parameters: {'id': newId, 'name': name, 'email': email},
        );
        if (created.isEmpty) return 'accountExists';
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolMember" ("schoolId", "userId", role)
          VALUES (@schoolId, @userId, 'MEMBER')
        '''),
          parameters: {'schoolId': schoolId, 'userId': newId},
        );
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolClassMember" ("schoolId", "classId", "userId")
          VALUES (@schoolId, @classId, @userId)
        '''),
          parameters: {
            'schoolId': schoolId,
            'classId': classId,
            'userId': newId,
          },
        );
        return 'accountCreated';
      }
      if (intent == 'removeMember') {
        final memberId = fields['userId'] ?? '';
        if (memberId.isEmpty || memberId.length > 128) return 'invalid';
        final changed = await tx.execute(
          Sql.named('''
          DELETE FROM "SchoolClassMember" WHERE "schoolId" = @schoolId AND "classId" = @classId
            AND "userId" = @memberId RETURNING "userId"
        '''),
          parameters: {
            'schoolId': schoolId,
            'classId': classId,
            'memberId': memberId,
          },
        );
        return changed.isEmpty ? 'memberMissing' : 'saved';
      }
      if (intent == 'transfer') {
        if (!admin) return 'missing';
        final teacherId = fields['userId'] ?? '';
        if (teacherId.isEmpty || teacherId.length > 128) return 'invalid';
        final teachers = await tx.execute(
          Sql.named('''
          SELECT sm."userId" FROM "SchoolMember" sm JOIN "User" u ON u.id = sm."userId"
          WHERE sm."schoolId" = @schoolId AND sm."userId" = @teacherId
            AND sm.role IN ('ADMIN', 'TEACHER') AND u."emailVerified" = true
        '''),
          parameters: {'schoolId': schoolId, 'teacherId': teacherId},
        );
        if (teachers.isEmpty) return 'teacherMissing';
        await tx.execute(
          Sql.named('''
          UPDATE "SchoolClass" SET "teacherId" = @teacherId WHERE id = @classId
        '''),
          parameters: {'teacherId': teacherId, 'classId': classId},
        );
        return 'saved';
      }
      return 'invalid';
    });
  }

  Future<Map<String, dynamic>?> schoolApplication(String userId) async {
    final result = await rows(
      '''
      SELECT name, cast(status as text) AS status FROM "SchoolApplication"
      WHERE "userId" = @userId LIMIT 1
    ''',
      {'userId': userId},
    );
    return result.isEmpty ? null : result.first;
  }

  Future<String> submitSchoolApplication(
    String userId,
    Map<String, String> fields,
  ) async {
    final name = (fields['name'] ?? '').trim();
    final location = (fields['location'] ?? '').trim();
    final description = (fields['description'] ?? '').trim();
    if (name.length < 2 ||
        name.length > 120 ||
        location.length < 2 ||
        location.length > 120 ||
        description.length < 10 ||
        description.length > 1000 ||
        fields['authorized'] != 'on')
      return 'invalid';
    return pool.runTx((tx) async {
      await tx.execute(
        Sql.named('SELECT id FROM "User" WHERE id = @userId FOR UPDATE'),
        parameters: {'userId': userId},
      );
      final previous = await tx.execute(
        Sql.named('''
        SELECT cast(status as text) AS status FROM "SchoolApplication" WHERE "userId" = @userId
      '''),
        parameters: {'userId': userId},
      );
      if (previous.isNotEmpty &&
          previous.first.toColumnMap()['status'] != 'REJECTED')
        return 'exists';
      if (previous.isNotEmpty) {
        await tx.execute(
          Sql.named('''
          UPDATE "SchoolApplication" SET id = @id, name = @name, location = @location,
            description = @description, status = 'PENDING', "submittedAt" = now(), "reviewedAt" = NULL
          WHERE "userId" = @userId
        '''),
          parameters: {
            'id': _uuid(),
            'name': name,
            'location': location,
            'description': description,
            'userId': userId,
          },
        );
      } else {
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolApplication" (id, "userId", name, location, description, status, "submittedAt")
          VALUES (@id, @userId, @name, @location, @description, 'PENDING', now())
        '''),
          parameters: {
            'id': _uuid(),
            'userId': userId,
            'name': name,
            'location': location,
            'description': description,
          },
        );
      }
      return 'submitted';
    });
  }

  Future<Map<String, dynamic>?> partnerApplication(String userId) async {
    final result = await rows(
      '''
      SELECT organization, cast(status as text) AS status FROM "PartnerApplication"
      WHERE "userId" = @userId LIMIT 1
    ''',
      {'userId': userId},
    );
    return result.isEmpty ? null : result.first;
  }

  Future<bool> hasProviderMembership(String userId) async {
    final result = await rows(
      '''
      SELECT "providerId" FROM "ProviderMember" WHERE "userId" = @userId LIMIT 1
    ''',
      {'userId': userId},
    );
    return result.isNotEmpty;
  }

  Future<String> submitPartnerApplication(
    String userId,
    Map<String, String> fields,
  ) async {
    final organization = (fields['organization'] ?? '').trim();
    final description = (fields['description'] ?? '').trim();
    if (organization.length < 2 ||
        organization.length > 100 ||
        description.length < 10 ||
        description.length > 1000 ||
        fields['authorized'] != 'on' ||
        fields['free'] != 'on')
      return 'invalid';
    return pool.runTx((tx) async {
      await tx.execute(
        Sql.named('SELECT id FROM "User" WHERE id = @userId FOR UPDATE'),
        parameters: {'userId': userId},
      );
      final member = await tx.execute(
        Sql.named('''
        SELECT "providerId" FROM "ProviderMember" WHERE "userId" = @userId LIMIT 1
      '''),
        parameters: {'userId': userId},
      );
      if (member.isNotEmpty) return 'exists';
      final previous = await tx.execute(
        Sql.named('''
        SELECT cast(status as text) AS status FROM "PartnerApplication" WHERE "userId" = @userId
      '''),
        parameters: {'userId': userId},
      );
      if (previous.isNotEmpty &&
          previous.first.toColumnMap()['status'] != 'REJECTED')
        return 'exists';
      if (previous.isNotEmpty) {
        await tx.execute(
          Sql.named('''
          UPDATE "PartnerApplication" SET id = @id, organization = @organization,
            description = @description, status = 'PENDING', "submittedAt" = now(), "reviewedAt" = NULL
          WHERE "userId" = @userId
        '''),
          parameters: {
            'id': _uuid(),
            'organization': organization,
            'description': description,
            'userId': userId,
          },
        );
      } else {
        await tx.execute(
          Sql.named('''
          INSERT INTO "PartnerApplication" (id, "userId", organization, description, status, "submittedAt")
          VALUES (@id, @userId, @organization, @description, 'PENDING', now())
        '''),
          parameters: {
            'id': _uuid(),
            'userId': userId,
            'organization': organization,
            'description': description,
          },
        );
      }
      return 'submitted';
    });
  }

  Future<String?> tutorApplicationStatus(String userId) async {
    final result = await rows(
      'SELECT status::text FROM "TutorApplication" WHERE "userId" = @userId',
      {'userId': userId},
    );
    return result.firstOrNull?['status'] as String?;
  }

  Future<String> submitTutorApplication(
    UserAccount user,
    Map<String, String> fields,
    MailService? mail,
    String origin,
  ) async {
    final input = fields['birthDate'] ?? '';
    final responsibilityName = (fields['responsibilityName'] ?? '').trim();
    final birth = DateTime.tryParse(input);
    final now = DateTime.now().toUtc();
    if (fields['agreement'] != tutorAgreementVersion ||
        fields['terms'] != 'accepted' ||
        fields['responsibility'] != tutorResponsibilityVersion ||
        responsibilityName.length < 3 ||
        responsibilityName.length > 120 ||
        !RegExp(r'^\S+(?:\s+\S+)+$').hasMatch(responsibilityName) ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(input) ||
        birth == null ||
        birth.toIso8601String().substring(0, 10) != input ||
        birth.isAfter(DateTime(now.year, now.month, now.day)) ||
        birth.year < now.year - 120) {
      return 'invalid';
    }
    final birthday = (birth.month, birth.day);
    final today = (now.month, now.day);
    final under18 =
        now.year - birth.year < 18 ||
        (now.year - birth.year == 18 &&
            (today.$1 < birthday.$1 ||
                today.$1 == birthday.$1 && today.$2 < birthday.$2));
    final guardianEmail = (fields['guardianEmail'] ?? '').trim().toLowerCase();
    if (under18 &&
        (!_validEmail(guardianEmail) ||
            guardianEmail == user.email.toLowerCase())) {
      return 'guardianEmail';
    }
    if (under18 && mail == null) return 'mailUnavailable';
    final inserted = await rows(
      '''
      INSERT INTO "TutorApplication" ("userId", "agreementVersion", "responsibilityName",
        "responsibilityVersion", "responsibilityAcceptedAt", status,
        "requiresGuardianConsent", "guardianEmail")
      VALUES (@userId, @version, @name, @responsibilityVersion, now(),
        CAST(@status AS "TutorApplicationStatus"), @under18, @email)
      ON CONFLICT ("userId") DO UPDATE SET
        "agreementVersion" = EXCLUDED."agreementVersion",
        "responsibilityName" = EXCLUDED."responsibilityName",
        "responsibilityVersion" = EXCLUDED."responsibilityVersion",
        "responsibilityAcceptedAt" = EXCLUDED."responsibilityAcceptedAt",
        status = EXCLUDED.status,
        "requiresGuardianConsent" = EXCLUDED."requiresGuardianConsent",
        "guardianEmail" = EXCLUDED."guardianEmail",
        "guardianTokenHash" = NULL,
        "guardianExpiresAt" = NULL,
        "guardianSentAt" = NULL,
        "guardianConsentedAt" = NULL,
        "reviewedAt" = NULL,
        "submittedAt" = now()
      WHERE "TutorApplication".status IN ('REJECTED', 'GUARDIAN_DECLINED', 'APPROVED')
      RETURNING "userId"
    ''',
      {
        'userId': user.id,
        'version': tutorAgreementVersion,
        'name': responsibilityName,
        'responsibilityVersion': tutorResponsibilityVersion,
        'status': under18 ? 'AWAITING_GUARDIAN' : 'PENDING_REVIEW',
        'under18': under18,
        'email': under18 ? guardianEmail : null,
      },
    );
    if (inserted.isEmpty) return 'exists';
    return under18 ? sendTutorGuardianConsent(user, mail, origin) : 'submitted';
  }

  Future<String> sendTutorGuardianConsent(
    UserAccount user,
    MailService? mail,
    String origin,
  ) async {
    if (mail == null) return 'mailUnavailable';
    final token = _randomToken(32);
    final pending = await rows(
      '''
      UPDATE "TutorApplication" SET "guardianTokenHash" = @hash, "guardianSentAt" = now(),
        "guardianExpiresAt" = now() + interval '7 days'
      WHERE "userId" = @userId AND status = 'AWAITING_GUARDIAN'
        AND ("guardianSentAt" IS NULL OR "guardianSentAt" <= now() - interval '5 minutes')
      RETURNING "guardianEmail"
    ''',
      {'hash': _hmac('tutor-guardian:$token'), 'userId': user.id},
    );
    if (pending.isEmpty) return 'wait';
    final link = Uri.parse(origin)
        .replace(path: '/Tutor/consent', queryParameters: {'token': token});
    try {
      await mail.sendTutorConsent(
        pending.first['guardianEmail'] as String,
        user.name,
        link,
      );
      return 'sent';
    } catch (_) {
      return 'mailUnavailable';
    }
  }

  Future<String?> tutorGuardianApplicant(String token, String? viewerId) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(token)) return null;
    final result = await rows(
      '''
      SELECT u.name FROM "TutorApplication" a JOIN "User" u ON u.id = a."userId"
      WHERE a."guardianTokenHash" = @hash AND a.status = 'AWAITING_GUARDIAN'
        AND a."guardianExpiresAt" > now() AND a."userId" IS DISTINCT FROM CAST(@viewerId AS text)
    ''',
      {'hash': _hmac('tutor-guardian:$token'), 'viewerId': viewerId},
    );
    return result.firstOrNull?['name'] as String?;
  }

  Future<bool> decideTutorGuardianConsent(
    String token,
    String? viewerId,
    bool approve,
  ) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(token)) return false;
    final result = await rows(
      '''
      UPDATE "TutorApplication" SET status = CAST(@status AS "TutorApplicationStatus"),
        "guardianConsentedAt" = CASE WHEN CAST(@approve AS boolean) THEN now() END,
        "guardianTokenHash" = NULL, "guardianExpiresAt" = NULL, "guardianEmail" = NULL
      WHERE "guardianTokenHash" = @hash AND status = 'AWAITING_GUARDIAN' AND "guardianExpiresAt" > now()
        AND "userId" IS DISTINCT FROM CAST(@viewerId AS text)
      RETURNING "userId"
    ''',
      {
        'hash': _hmac('tutor-guardian:$token'),
        'viewerId': viewerId,
        'approve': approve,
        'status': approve ? 'PENDING_REVIEW' : 'GUARDIAN_DECLINED',
      },
    );
    return result.isNotEmpty;
  }

  Future<List<Map<String, dynamic>>> tutorApplicationsForReview(
    String adminId,
  ) => rows(
    '''
    SELECT a."userId", u.name, a.status::text, a."requiresGuardianConsent",
      a."guardianConsentedAt" IS NOT NULL AS "guardianConsented"
    FROM "TutorApplication" a JOIN "User" u ON u.id = a."userId"
    WHERE a.status IN ('AWAITING_GUARDIAN', 'PENDING_REVIEW')
      AND EXISTS (SELECT 1 FROM "User" admin WHERE admin.id = @adminId AND admin."isAdmin")
    ORDER BY a.status = 'PENDING_REVIEW' DESC, a."submittedAt", a."userId"
    LIMIT 100
  ''',
    {'adminId': adminId},
  );

  Future<bool> reviewTutorApplication(
    String adminId,
    String userId,
    bool approve,
  ) async {
    final result = await rows(
      '''
      WITH reviewed AS (
        UPDATE "TutorApplication" SET status = CAST(@status AS "TutorApplicationStatus"), "reviewedAt" = now()
        WHERE "userId" = @userId AND status = 'PENDING_REVIEW'
          AND (NOT "requiresGuardianConsent" OR "guardianConsentedAt" IS NOT NULL)
          AND EXISTS (SELECT 1 FROM "User" admin WHERE admin.id = @adminId AND admin."isAdmin" AND admin."emailVerified")
        RETURNING "userId", status
      ), wallet AS (
        INSERT INTO "TutorWallet" ("userId", points)
        SELECT "userId", 0 FROM reviewed WHERE status = 'APPROVED'
        ON CONFLICT ("userId") DO NOTHING
      )
      SELECT "userId" FROM reviewed
    ''',
      {
        'adminId': adminId,
        'userId': userId,
        'status': approve ? 'APPROVED' : 'REJECTED',
      },
    );
    return result.isNotEmpty;
  }

  Future<List<Map<String, dynamic>>> pendingSchoolApplications() => rows('''
    SELECT a.id, a.name, a.location, a.description, u.email
    FROM "SchoolApplication" a JOIN "User" u ON u.id = a."userId"
    WHERE a.status = 'PENDING' ORDER BY a."submittedAt" ASC
  ''');

  Future<List<Map<String, dynamic>>> pendingPartnerApplications() => rows('''
    SELECT a.id, a.organization, a.description, u.email
    FROM "PartnerApplication" a JOIN "User" u ON u.id = a."userId"
    WHERE a.status = 'PENDING' ORDER BY a."submittedAt" ASC
  ''');

  Future<List<Map<String, dynamic>>> adminUsers() => rows('''
    SELECT id, name, email, "isAdmin", "emailVerified" FROM "User" ORDER BY email ASC
  ''');

  Future<List<Map<String, dynamic>>> adminGroups() => rows('''
    SELECT id, name, subject, description, capacity FROM "LearningGroup" ORDER BY name ASC
  ''');

  Future<List<Map<String, dynamic>>> adminProviders() => rows('''
    SELECT id, name, verified FROM "RoomProvider" ORDER BY name ASC
  ''');

  Future<List<Map<String, dynamic>>> adminRooms() => rows('''
    SELECT r.id, r.name, r.active, p.name AS "providerName"
    FROM "Room" r JOIN "RoomProvider" p ON p.id = r."providerId" ORDER BY r.name ASC
  ''');

  Future<List<Map<String, dynamic>>> adminSchools() => rows('''
    SELECT s.id, s.name, (SELECT count(*)::int FROM "SchoolMember" sm
      WHERE sm."schoolId" = s.id) AS members FROM "School" s ORDER BY s.name ASC
  ''');

  Future<List<Map<String, dynamic>>> adminBookings() => rows('''
    SELECT id, number, "roomName", cast(status as text) AS status, start,
      to_char(start AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "startLocal"
    FROM "RoomBooking" ORDER BY start DESC LIMIT 100
  ''');

  Future<String> administer(String adminId, Map<String, String> fields) async {
    final intent = fields['intent'] ?? '';
    final id = fields['id'] ?? '';
    final name = (fields['name'] ?? '').trim();
    final email = (fields['email'] ?? '').trim().toLowerCase();
    final password = fields['password'] ?? '';
    String? encoded;
    if (intent == 'createAccount') {
      if (name.length < 2 ||
          name.length > 100 ||
          !_validEmail(email) ||
          password.length < 12 ||
          password.length > 128)
        return 'invalid';
      encoded = await _hashPasswordAsync(password);
    }
    return pool.runTx((tx) async {
      await tx.execute('SELECT pg_advisory_xact_lock(718361922)');
      final admin = await tx.execute(
        Sql.named('''
        SELECT id FROM "User" WHERE id = @adminId AND "isAdmin" = true AND "emailVerified" = true
      '''),
        parameters: {'adminId': adminId},
      );
      if (admin.isEmpty) return 'missing';
      if (intent == 'createAccount') {
        final existing = await tx.execute(
          Sql.named('SELECT id FROM "User" WHERE email = @email'),
          parameters: {'email': email},
        );
        if (existing.isNotEmpty) return 'exists';
        final userId = _uuid();
        await tx.execute(
          Sql.named('''
          INSERT INTO "User" (id, name, email, "emailVerified", "isAdmin", "createdAt", "updatedAt")
          VALUES (@id, @name, @email, true, false, now(), now())
        '''),
          parameters: {'id': userId, 'name': name, 'email': email},
        );
        await tx.execute(
          Sql.named('''
          INSERT INTO "Account" (id, "accountId", "providerId", "userId", password, "createdAt", "updatedAt")
          VALUES (@id, @userId, 'credential', @userId, @password, now(), now())
        '''),
          parameters: {'id': _uuid(), 'userId': userId, 'password': encoded},
        );
        return 'saved';
      }
      if ((id.isEmpty || id.length > 128) &&
          intent != 'createSchool' &&
          intent != 'createProvider')
        return 'invalid';
      if (intent == 'grant' || intent == 'revoke') {
        if (id == adminId && intent == 'revoke') return 'self';
        final changed = await tx.execute(
          Sql.named('''
          UPDATE "User" SET "isAdmin" = @grant WHERE id = @id AND
            (cast(@grant as boolean) = false OR "emailVerified" = true) RETURNING id
        '''),
          parameters: {'grant': intent == 'grant', 'id': id},
        );
        return changed.isEmpty ? 'missing' : 'saved';
      }
      if (intent == 'sessions') {
        if (id == adminId) return 'self';
        await tx.execute(
          Sql.named('DELETE FROM "Session" WHERE "userId" = @id'),
          parameters: {'id': id},
        );
        return 'saved';
      }
      final renames = <String, (String, int)>{
        'renameAccount': ('"User"', 100),
        'renameProvider': ('"RoomProvider"', 100),
        'renameRoom': ('"Room"', 100),
        'renameSchool': ('"School"', 120),
        'renameClass': ('"SchoolClass"', 80),
      };
      if (renames.containsKey(intent)) {
        final table = renames[intent]!.$1;
        final maxLength = renames[intent]!.$2;
        if (name.length < 2 || name.length > maxLength) return 'invalid';
        final changed = await tx.execute(
          Sql.named(
            'UPDATE $table SET name = @name WHERE id = @id RETURNING id',
          ),
          parameters: {'name': name, 'id': id},
        );
        return changed.isEmpty ? 'missing' : 'saved';
      }
      if (intent == 'editGroup') {
        final subject = (fields['subject'] ?? '').trim();
        final description = (fields['description'] ?? '').trim();
        final capacity = int.tryParse(fields['capacity'] ?? '');
        if (name.length < 3 ||
            name.length > 80 ||
            subject.length < 2 ||
            subject.length > 60 ||
            description.length < 10 ||
            description.length > 1000 ||
            capacity == null ||
            capacity < 2 ||
            capacity > 50)
          return 'invalid';
        final group = await tx.execute(
          Sql.named('SELECT id FROM "LearningGroup" WHERE id = @id FOR UPDATE'),
          parameters: {'id': id},
        );
        if (group.isEmpty) return 'missing';
        final count = await tx.execute(
          Sql.named('''
          SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @id
        '''),
          parameters: {'id': id},
        );
        if (capacity < (count.first.toColumnMap()['members'] as int))
          return 'capacity';
        await tx.execute(
          Sql.named('''
          UPDATE "LearningGroup" SET name = @name, subject = @subject,
            description = @description, capacity = @capacity WHERE id = @id
        '''),
          parameters: {
            'name': name,
            'subject': subject,
            'description': description,
            'capacity': capacity,
            'id': id,
          },
        );
        return 'saved';
      }
      if (intent == 'deleteGroup') {
        final changed = await tx.execute(
          Sql.named('DELETE FROM "LearningGroup" WHERE id = @id RETURNING id'),
          parameters: {'id': id},
        );
        return changed.isEmpty ? 'missing' : 'saved';
      }
      if (intent == 'createSchool') {
        final schoolName = name;
        final administratorEmail = (fields['administratorEmail'] ?? '')
            .trim()
            .toLowerCase();
        if (schoolName.length < 2 ||
            schoolName.length > 120 ||
            !_validEmail(administratorEmail))
          return 'invalid';
        final users = await tx.execute(
          Sql.named('''
          SELECT id FROM "User" WHERE email = @email AND "emailVerified" = true LIMIT 1
        '''),
          parameters: {'email': administratorEmail},
        );
        if (users.isEmpty) return 'missing';
        final schoolId = _uuid();
        await tx.execute(
          Sql.named('INSERT INTO "School" (id, name) VALUES (@id, @name)'),
          parameters: {'id': schoolId, 'name': schoolName},
        );
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolMember" ("schoolId", "userId", role)
          VALUES (@schoolId, @userId, 'ADMIN')
        '''),
          parameters: {
            'schoolId': schoolId,
            'userId': users.first.toColumnMap()['id'],
          },
        );
        return 'saved';
      }
      if (intent == 'addSchoolAdmin' || intent == 'removeSchoolAdmin') {
        final targetEmail = (fields['email'] ?? '').trim().toLowerCase();
        if (!_isUuid(id) || !_validEmail(targetEmail)) return 'invalid';
        await tx.execute(
          Sql.named('SELECT id FROM "School" WHERE id = @id FOR UPDATE'),
          parameters: {'id': id},
        );
        final users = await tx.execute(
          Sql.named('''
          SELECT u.id FROM "User" u WHERE u.email = @email AND u."emailVerified" = true LIMIT 1
        '''),
          parameters: {'email': targetEmail},
        );
        if (users.isEmpty) return 'missing';
        final targetId = users.first.toColumnMap()['id'];
        if (intent == 'removeSchoolAdmin') {
          final count = await tx.execute(
            Sql.named('''
            SELECT count(*)::int AS count FROM "SchoolMember"
            WHERE "schoolId" = @schoolId AND role = 'ADMIN'
          '''),
            parameters: {'schoolId': id},
          );
          if ((count.first.toColumnMap()['count'] as int) <= 1)
            return 'lastSchoolAdmin';
          final changed = await tx.execute(
            Sql.named('''
            UPDATE "SchoolMember" SET role = 'MEMBER' WHERE "schoolId" = @schoolId
              AND "userId" = @userId AND role = 'ADMIN' RETURNING "userId"
          '''),
            parameters: {'schoolId': id, 'userId': targetId},
          );
          return changed.isEmpty ? 'missing' : 'saved';
        }
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolMember" ("schoolId", "userId", role)
          VALUES (@schoolId, @userId, 'ADMIN')
          ON CONFLICT ("schoolId", "userId") DO UPDATE SET role = 'ADMIN'
        '''),
          parameters: {'schoolId': id, 'userId': targetId},
        );
        return 'saved';
      }
      if (intent == 'createProvider') {
        if (name.length < 2 || name.length > 100) return 'invalid';
        await tx.execute(
          Sql.named('''
          INSERT INTO "RoomProvider" (id, name, verified) VALUES (@id, @name, false)
        '''),
          parameters: {'id': _uuid(), 'name': name},
        );
        return 'saved';
      }
      if (intent == 'deleteProvider') {
        if (!_isUuid(id) || fields['confirm'] != 'yes') return 'invalid';
        final provider = await tx.execute(
          Sql.named('SELECT id FROM "RoomProvider" WHERE id = @id FOR UPDATE'),
          parameters: {'id': id},
        );
        if (provider.isEmpty) return 'missing';
        final bookings = await tx.execute(
          Sql.named('''
          SELECT count(*)::int AS count FROM "RoomBooking" b
          JOIN "Room" r ON r.id = b."roomId" WHERE r."providerId" = @id
        '''),
          parameters: {'id': id},
        );
        if ((bookings.first.toColumnMap()['count'] as int) > 0)
          return 'providerHasBookings';
        await tx.execute(
          Sql.named('DELETE FROM "Room" WHERE "providerId" = @id'),
          parameters: {'id': id},
        );
        await tx.execute(
          Sql.named('DELETE FROM "RoomProvider" WHERE id = @id'),
          parameters: {'id': id},
        );
        return 'saved';
      }
      if (intent == 'verifyProvider' || intent == 'unverifyProvider') {
        final changed = await tx.execute(
          Sql.named('''
          UPDATE "RoomProvider" SET verified = @verified WHERE id = @id RETURNING id
        '''),
          parameters: {'verified': intent == 'verifyProvider', 'id': id},
        );
        return changed.isEmpty ? 'missing' : 'saved';
      }
      if (intent == 'addPartner' || intent == 'removePartner') {
        final targetId = fields['userId'] ?? '';
        if (targetId.isEmpty || targetId.length > 128) return 'invalid';
        if (intent == 'removePartner') {
          await tx.execute(
            Sql.named('''
            DELETE FROM "ProviderMember" WHERE "providerId" = @providerId AND "userId" = @userId
          '''),
            parameters: {'providerId': id, 'userId': targetId},
          );
          return 'saved';
        }
        final valid = await tx.execute(
          Sql.named('''
          SELECT p.id FROM "RoomProvider" p JOIN "User" u ON u.id = @userId
          WHERE p.id = @providerId AND u."emailVerified" = true LIMIT 1
        '''),
          parameters: {'providerId': id, 'userId': targetId},
        );
        if (valid.isEmpty) return 'missing';
        await tx.execute(
          Sql.named('''
          INSERT INTO "ProviderMember" ("providerId", "userId") VALUES (@providerId, @userId)
          ON CONFLICT DO NOTHING
        '''),
          parameters: {'providerId': id, 'userId': targetId},
        );
        return 'saved';
      }
      if (intent == 'activateRoom' || intent == 'deactivateRoom') {
        final changed = await tx.execute(
          Sql.named('''
          UPDATE "Room" SET active = @active WHERE id = @id RETURNING id
        '''),
          parameters: {'active': intent == 'activateRoom', 'id': id},
        );
        return changed.isEmpty ? 'missing' : 'saved';
      }
      if (intent == 'cancelBooking') {
        final booking = await tx.execute(
          Sql.named('''
          SELECT "userId" FROM "RoomBooking" WHERE id = @id FOR UPDATE
        '''),
          parameters: {'id': id},
        );
        if (booking.isEmpty) return 'missing';
        final changed = await tx.execute(
          Sql.named('''
          UPDATE "RoomBooking" SET status = 'CANCELLED' WHERE id = @id AND
            status = 'CONFIRMED' AND start > now() RETURNING id
        '''),
          parameters: {'id': id},
        );
        if (changed.isEmpty) return 'booking';
        await tx.execute(
          Sql.named('DELETE FROM "CalendarEvent" WHERE "bookingId" = @id'),
          parameters: {'id': id},
        );
        await tx.execute(
          Sql.named('''
          DELETE FROM "BookingMail" WHERE "bookingId" = @id AND "sentAt" IS NULL
        '''),
          parameters: {'id': id},
        );
        return 'saved';
      }
      return 'invalid';
    });
  }

  Future<String> reviewApplication(
    String adminId,
    String id,
    bool school,
    bool approve,
  ) async {
    if (!_isUuid(id)) return 'invalid';
    return pool.runTx((tx) async {
      await tx.execute('SELECT pg_advisory_xact_lock(718361922)');
      final admin = await tx.execute(
        Sql.named('''
        SELECT id FROM "User" WHERE id = @adminId AND "isAdmin" = true AND "emailVerified" = true
      '''),
        parameters: {'adminId': adminId},
      );
      if (admin.isEmpty) return 'missing';
      if (school) {
        final apps = await tx.execute(
          Sql.named('''
          SELECT a."userId", a.name FROM "SchoolApplication" a
          WHERE a.id = @id AND a.status = 'PENDING' FOR UPDATE
        '''),
          parameters: {'id': id},
        );
        if (apps.isEmpty) return 'missing';
        final app = apps.first.toColumnMap();
        await tx.execute(
          Sql.named('SELECT id FROM "User" WHERE id = @userId FOR UPDATE'),
          parameters: {'userId': app['userId']},
        );
        final changed = await tx.execute(
          Sql.named('''
          UPDATE "SchoolApplication" SET status = CASE WHEN cast(@approve as boolean)
            THEN 'APPROVED'::"SchoolApplicationStatus" ELSE 'REJECTED'::"SchoolApplicationStatus" END,
            "reviewedAt" = now()
          WHERE id = @id AND status = 'PENDING' AND EXISTS
            (SELECT 1 FROM "User" WHERE id = @userId AND "emailVerified" = true) RETURNING id
        '''),
          parameters: {'approve': approve, 'id': id, 'userId': app['userId']},
        );
        if (changed.isEmpty) return 'missing';
        if (approve) {
          final schoolId = _uuid();
          await tx.execute(
            Sql.named('INSERT INTO "School" (id, name) VALUES (@id, @name)'),
            parameters: {'id': schoolId, 'name': app['name']},
          );
          await tx.execute(
            Sql.named('''
            INSERT INTO "SchoolMember" ("schoolId", "userId", role)
            VALUES (@schoolId, @userId, 'ADMIN')
          '''),
            parameters: {'schoolId': schoolId, 'userId': app['userId']},
          );
        }
        return 'saved';
      }
      final apps = await tx.execute(
        Sql.named('''
        SELECT a."userId", a.organization FROM "PartnerApplication" a
        WHERE a.id = @id AND a.status = 'PENDING' FOR UPDATE
      '''),
        parameters: {'id': id},
      );
      if (apps.isEmpty) return 'missing';
      final app = apps.first.toColumnMap();
      await tx.execute(
        Sql.named('SELECT id FROM "User" WHERE id = @userId FOR UPDATE'),
        parameters: {'userId': app['userId']},
      );
      if (approve) {
        final member = await tx.execute(
          Sql.named('''
          SELECT "providerId" FROM "ProviderMember" WHERE "userId" = @userId LIMIT 1
        '''),
          parameters: {'userId': app['userId']},
        );
        if (member.isNotEmpty) return 'partnerExists';
      }
      final changed = await tx.execute(
        Sql.named('''
        UPDATE "PartnerApplication" SET status = CASE WHEN cast(@approve as boolean)
          THEN 'APPROVED'::"PartnerApplicationStatus" ELSE 'REJECTED'::"PartnerApplicationStatus" END,
          "reviewedAt" = now()
        WHERE id = @id AND status = 'PENDING' AND EXISTS
          (SELECT 1 FROM "User" WHERE id = @userId AND "emailVerified" = true) RETURNING id
      '''),
        parameters: {'approve': approve, 'id': id, 'userId': app['userId']},
      );
      if (changed.isEmpty) return 'missing';
      if (approve) {
        final providerId = _uuid();
        await tx.execute(
          Sql.named('''
          INSERT INTO "RoomProvider" (id, name, verified) VALUES (@id, @name, true)
        '''),
          parameters: {'id': providerId, 'name': app['organization']},
        );
        await tx.execute(
          Sql.named('''
          INSERT INTO "ProviderMember" ("providerId", "userId") VALUES (@providerId, @userId)
        '''),
          parameters: {'providerId': providerId, 'userId': app['userId']},
        );
      }
      return 'saved';
    });
  }

  Future<List<Map<String, dynamic>>> partnerProfiles() => rows('''
    SELECT p.id, p.name, p.description, p.website, (l."partnerId" IS NOT NULL) AS "hasLogo"
    FROM "PartnerProfile" p LEFT JOIN "PartnerLogo" l ON l."partnerId" = p.id
    WHERE p.published = true ORDER BY p."sortOrder" ASC, p.name ASC, p.id ASC
  ''');

  Future<List<Map<String, dynamic>>> adminPartnerProfiles() => rows('''
    SELECT p.id, p.name, p.description, p.website, p.published,
      p."sortOrder", (l."partnerId" IS NOT NULL) AS "hasLogo"
    FROM "PartnerProfile" p LEFT JOIN "PartnerLogo" l ON l."partnerId" = p.id
    ORDER BY p."sortOrder", p.name, p.id
  ''');

  Future<String> managePartnerProfile(
    String adminId,
    Map<String, String> fields,
  ) async {
    final intent = fields['intent'] ?? '';
    final id = fields['id'] ?? '';
    final name = (fields['name'] ?? '').trim();
    final description = (fields['description'] ?? '').trim();
    final website = (fields['website'] ?? '').trim();
    final order = int.tryParse(fields['sortOrder'] ?? '');
    if (intent == 'save') {
      if (id.isNotEmpty && !_isUuid(id) ||
          name.length < 2 ||
          name.length > 100 ||
          description.length < 5 ||
          description.length > 500 ||
          website.length > 500 ||
          order == null ||
          order < 1 ||
          order > 1000)
        return 'invalid';
      if (website.isNotEmpty) {
        final url = Uri.tryParse(website);
        if (url == null ||
            url.scheme != 'https' ||
            url.host.isEmpty ||
            url.userInfo.isNotEmpty)
          return 'invalid';
      }
    } else if (!_isUuid(id) ||
        !{'publish', 'unpublish', 'removeLogo'}.contains(intent)) {
      return 'invalid';
    }
    return pool.runTx((tx) async {
      await tx.execute('SELECT pg_advisory_xact_lock(718361922)');
      final admin = await tx.execute(
        Sql.named('''
        SELECT id FROM "User" WHERE id = @adminId AND "isAdmin" = true AND "emailVerified" = true
      '''),
        parameters: {'adminId': adminId},
      );
      if (admin.isEmpty) return 'missing';
      if (intent == 'save') {
        final result = id.isEmpty
            ? await tx.execute(
                Sql.named('''
          INSERT INTO "PartnerProfile" (id, name, description, website, "sortOrder")
          VALUES (@id, @name, @description, @website, @sortOrder) RETURNING id
        '''),
                parameters: {
                  'id': _uuid(),
                  'name': name,
                  'description': description,
                  'website': website.isEmpty ? null : website,
                  'sortOrder': order,
                },
              )
            : await tx.execute(
                Sql.named('''
            UPDATE "PartnerProfile" SET name = @name, description = @description,
              website = @website, "sortOrder" = @sortOrder WHERE id = @id RETURNING id
          '''),
                parameters: {
                  'id': id,
                  'name': name,
                  'description': description,
                  'website': website.isEmpty ? null : website,
                  'sortOrder': order,
                },
              );
        return result.isEmpty ? 'missing' : 'saved';
      }
      if (intent == 'removeLogo') {
        await tx.execute(
          Sql.named('DELETE FROM "PartnerLogo" WHERE "partnerId" = @id'),
          parameters: {'id': id},
        );
        return 'saved';
      }
      final changed = await tx.execute(
        Sql.named('''
        UPDATE "PartnerProfile" SET published = @published WHERE id = @id RETURNING id
      '''),
        parameters: {'published': intent == 'publish', 'id': id},
      );
      return changed.isEmpty ? 'missing' : 'saved';
    });
  }

  Future<String> savePartnerLogo(
    String adminId,
    String id,
    List<int> logo,
  ) async {
    if (!_isUuid(id) || logo.isEmpty || logo.length > 256 * 1024) return 'logo';
    return pool.runTx((tx) async {
      await tx.execute('SELECT pg_advisory_xact_lock(718361922)');
      final admin = await tx.execute(
        Sql.named('''
        SELECT id FROM "User" WHERE id = @adminId AND "isAdmin" = true AND "emailVerified" = true
      '''),
        parameters: {'adminId': adminId},
      );
      if (admin.isEmpty) return 'missing';
      final profile = await tx.execute(
        Sql.named('SELECT id FROM "PartnerProfile" WHERE id = @id'),
        parameters: {'id': id},
      );
      if (profile.isEmpty) return 'missing';
      await tx.execute(
        Sql.named('''
        INSERT INTO "PartnerLogo" ("partnerId", data) VALUES (@id, @data)
        ON CONFLICT ("partnerId") DO UPDATE SET data = EXCLUDED.data
      '''),
        parameters: {'id': id, 'data': logo},
      );
      return 'saved';
    });
  }

  Future<List<int>?> partnerLogo(String id) async {
    if (!_isUuid(id)) return null;
    final result = await rows(
      '''
      SELECT l.data FROM "PartnerLogo" l JOIN "PartnerProfile" p ON p.id = l."partnerId"
      WHERE l."partnerId" = @id AND p.published = true LIMIT 1
    ''',
      {'id': id},
    );
    return result.isEmpty ? null : result.first['data'] as List<int>;
  }

  Future<List<Map<String, dynamic>>> providers(UserAccount user) => rows(
    '''
    SELECT p.id, p.name FROM "RoomProvider" p
    WHERE p.verified = true AND (cast(@admin as boolean) = true OR EXISTS (
      SELECT 1 FROM "ProviderMember" pm WHERE pm."providerId" = p.id AND pm."userId" = @userId))
    ORDER BY p.name ASC
  ''',
    {'admin': user.isAdmin, 'userId': user.id},
  );

  Future<List<Map<String, dynamic>>> providerRooms(
    UserAccount user,
    String providerId,
  ) => rows(
    '''
    SELECT r.id, r.name, r.location, r.capacity, r.access FROM "Room" r
    JOIN "RoomProvider" p ON p.id = r."providerId"
    WHERE r."providerId" = @providerId AND r.active = true AND p.verified = true
      AND (cast(@admin as boolean) = true OR EXISTS (SELECT 1 FROM "ProviderMember" pm
        WHERE pm."providerId" = p.id AND pm."userId" = @userId))
    ORDER BY r.name ASC LIMIT 50
  ''',
    {'providerId': providerId, 'userId': user.id, 'admin': user.isAdmin},
  );

  Future<Map<String, dynamic>?> providerBooking(
    UserAccount user,
    String number,
  ) async {
    if (!_isUuid(number)) return null;
    final result = await rows(
      '''
      SELECT b.number, b."roomName", b.attendees, cast(b.status as text) AS status,
        to_char(b.start AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "startLocal",
        to_char(b."end" AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "endLocal"
      FROM "RoomBooking" b JOIN "Room" r ON r.id = b."roomId"
      JOIN "RoomProvider" p ON p.id = r."providerId"
      WHERE b.number = @number AND p.verified = true AND
        (cast(@admin as boolean) = true OR EXISTS (SELECT 1 FROM "ProviderMember" pm
          WHERE pm."providerId" = p.id AND pm."userId" = @userId)) LIMIT 1
    ''',
      {
        'number': number.toLowerCase(),
        'admin': user.isAdmin,
        'userId': user.id,
      },
    );
    return result.isEmpty ? null : result.first;
  }

  Future<String> createRoom(
    UserAccount user,
    Map<String, String> fields,
  ) async {
    final providerId = fields['providerId'] ?? '';
    final name = (fields['name'] ?? '').trim();
    final location = (fields['location'] ?? '').trim();
    final access = (fields['access'] ?? '').trim();
    final capacity = int.tryParse(fields['capacity'] ?? '');
    if (!_isUuid(providerId) ||
        name.length < 2 ||
        name.length > 100 ||
        location.length < 3 ||
        location.length > 250 ||
        access.length < 5 ||
        access.length > 1000 ||
        capacity == null ||
        capacity < 1 ||
        capacity > 100 ||
        fields['free'] != 'on' ||
        fields['openAccess'] != 'on')
      return 'invalid';
    final authorized = await rows(
      '''
      SELECT p.id FROM "RoomProvider" p WHERE p.id = @providerId AND p.verified = true AND
        (cast(@admin as boolean) = true OR EXISTS (SELECT 1 FROM "ProviderMember" pm
          WHERE pm."providerId" = p.id AND pm."userId" = @userId))
    ''',
      {'providerId': providerId, 'admin': user.isAdmin, 'userId': user.id},
    );
    if (authorized.isEmpty) return 'denied';
    await rows(
      '''
      INSERT INTO "Room" (id, "providerId", name, location, capacity, access, active)
      VALUES (@id, @providerId, @name, @location, @capacity, @access, true)
    ''',
      {
        'id': _uuid(),
        'providerId': providerId,
        'name': name,
        'location': location,
        'capacity': capacity,
        'access': access,
      },
    );
    return 'created';
  }

  Future<String> renameRoom(UserAccount user, String id, String name) async {
    final value = name.trim();
    if (!_isUuid(id) || value.length < 2 || value.length > 100)
      return 'invalid';
    final result = await rows(
      '''
      UPDATE "Room" r SET name = @name FROM "RoomProvider" p
      WHERE r.id = @id AND p.id = r."providerId" AND p.verified = true AND
        (cast(@admin as boolean) = true OR EXISTS (SELECT 1 FROM "ProviderMember" pm
          WHERE pm."providerId" = p.id AND pm."userId" = @userId)) RETURNING r.id
    ''',
      {'id': id, 'name': value, 'admin': user.isAdmin, 'userId': user.id},
    );
    return result.isEmpty ? 'denied' : 'renamed';
  }

  Future<String> deactivateRoom(UserAccount user, String id) async {
    if (!_isUuid(id)) return 'invalid';
    final result = await rows(
      '''
      UPDATE "Room" r SET active = false FROM "RoomProvider" p
      WHERE r.id = @id AND p.id = r."providerId" AND p.verified = true AND
        (cast(@admin as boolean) = true OR EXISTS (SELECT 1 FROM "ProviderMember" pm
          WHERE pm."providerId" = p.id AND pm."userId" = @userId)) RETURNING r.id
    ''',
      {'id': id, 'admin': user.isAdmin, 'userId': user.id},
    );
    return result.isEmpty ? 'denied' : 'deactivated';
  }

  Future<DateTime?> berlinInstant(String value) async {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$').hasMatch(value))
      return null;
    final result = await rows(
      '''
      SELECT (cast(@value as timestamp) AT TIME ZONE 'Europe/Berlin') AS instant,
        ((cast(@value as timestamp) AT TIME ZONE 'Europe/Berlin') AT TIME ZONE 'Europe/Berlin'
          = cast(@value as timestamp)) AS valid,
        (((cast(@value as timestamp) AT TIME ZONE 'Europe/Berlin') + interval '1 hour')
          AT TIME ZONE 'Europe/Berlin' = cast(@value as timestamp)) AS "ambiguousAfter",
        (((cast(@value as timestamp) AT TIME ZONE 'Europe/Berlin') - interval '1 hour')
          AT TIME ZONE 'Europe/Berlin' = cast(@value as timestamp)) AS "ambiguousBefore"
    ''',
      {'value': value},
    );
    final row = result.first;
    if (row['valid'] != true ||
        row['ambiguousAfter'] == true ||
        row['ambiguousBefore'] == true)
      return null;
    return row['instant'] as DateTime;
  }

  Future<String> addAvailability(
    UserAccount user,
    Map<String, String> fields,
  ) async {
    final roomId = fields['roomId'] ?? '';
    final start = await berlinInstant(fields['start'] ?? '');
    final end = await berlinInstant(fields['end'] ?? '');
    if (!_isUuid(roomId) ||
        start == null ||
        end == null ||
        !start.isAfter(DateTime.now()) ||
        end.difference(start) < const Duration(minutes: 15) ||
        end.difference(start) > const Duration(hours: 24))
      return 'invalid';
    return pool.runTx((tx) async {
      final result = await tx.execute(
        Sql.named('''
        SELECT r.id FROM "Room" r JOIN "RoomProvider" p ON p.id = r."providerId"
        WHERE r.id = @roomId AND r.active = true AND p.verified = true AND
          (cast(@admin as boolean) = true OR EXISTS (SELECT 1 FROM "ProviderMember" pm
            WHERE pm."providerId" = p.id AND pm."userId" = @userId)) FOR UPDATE OF r
      '''),
        parameters: {
          'roomId': roomId,
          'admin': user.isAdmin,
          'userId': user.id,
        },
      );
      if (result.isEmpty) return 'denied';
      await tx.execute(
        Sql.named('''
        INSERT INTO "RoomAvailability" (id, "roomId", start, "end")
        VALUES (@id, @roomId, @start, @end)
      '''),
        parameters: {
          'id': _uuid(),
          'roomId': roomId,
          'start': start,
          'end': end,
        },
      );
      return 'availability';
    });
  }

  Future<List<Map<String, dynamic>>> upcomingBookings(String userId) => rows(
    '''
    SELECT id, "roomName", start,
      to_char(start AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "startLocal"
    FROM "RoomBooking"
    WHERE "userId" = @userId AND start >= now() AND status = 'CONFIRMED'
    ORDER BY start ASC LIMIT 5
  ''',
    {'userId': userId},
  );

  Future<List<Map<String, dynamic>>> groups(String userId, String query) =>
      rows(
        '''
    SELECT g.id, g.name, g.description, g.subject, g.capacity,
      (SELECT count(*)::int FROM "GroupMember" count_member WHERE count_member."groupId" = g.id) AS members,
      (SELECT gm.owner FROM "GroupMember" gm WHERE gm."groupId" = g.id AND gm."userId" = @userId) AS owner
    FROM "LearningGroup" g
    WHERE g."schoolId" IS NULL AND (cast(@query as text) = '' OR
      g.subject ILIKE '%' || @query || '%' OR g.name ILIKE '%' || @query || '%')
    ORDER BY g."createdAt" DESC, g.id DESC LIMIT 50
  ''',
        {'userId': userId, 'query': query},
      );

  // School groups require both memberships, including after a school removes a member.
  static const _chatMembership = '''
    FROM "GroupMember" gm JOIN "LearningGroup" g ON g.id = gm."groupId"
    WHERE gm."userId" = @userId AND g.id = @groupId
      AND (g."schoolId" IS NULL OR EXISTS (
        SELECT 1 FROM "SchoolMember" sm WHERE sm."userId" = gm."userId" AND sm."schoolId" = g."schoolId"
      ))
  ''';

  Future<
    ({
      String name,
      String? schoolId,
      List<Map<String, dynamic>> messages,
      String? nextBefore,
    })?
  >
  groupChat(String userId, String groupId, String? before) async {
    if (!_isUuid(groupId)) return null;
    final result = await rows(
      '''
      WITH allowed AS (SELECT g.id, g.name, g."schoolId" $_chatMembership)
      SELECT a.name AS "groupName", a."schoolId", m.id, m.text, m."createdAt",
        m."authorId", u.name AS "authorName"
      FROM allowed a
      LEFT JOIN LATERAL (
        SELECT m.* FROM "GroupMessage" m
        WHERE m."groupId" = a.id AND (cast(@before as text) IS NULL OR
          (m."createdAt", m.id) < (SELECT c."createdAt", c.id FROM "GroupMessage" c
            WHERE c.id = @before AND c."groupId" = a.id))
        ORDER BY m."createdAt" DESC, m.id DESC
        LIMIT 51
      ) m ON true
      LEFT JOIN "User" u ON u.id = m."authorId"
      ORDER BY m."createdAt" DESC, m.id DESC
    ''',
      {'userId': userId, 'groupId': groupId, 'before': before},
    );
    if (result.isEmpty) return null;
    final messages = result
        .where((row) => row['id'] != null)
        .take(50)
        .map(
          (row) => {
            'id': row['id'],
            'text': row['text'],
            'createdAt': row['createdAt'],
            'author': {'id': row['authorId'], 'name': row['authorName']},
          },
        )
        .toList();
    return (
      name: result.first['groupName'] as String,
      schoolId: result.first['schoolId'] as String?,
      messages: messages,
      nextBefore: result.length > 50 ? messages.last['id'] as String : null,
    );
  }

  Future<({String status, Map<String, dynamic>? message})> sendGroupMessage(
    UserAccount user,
    String groupId,
    String input,
  ) async {
    if (!_isUuid(groupId)) return (status: 'missing', message: null);
    final text = input.trim();
    if (text.isEmpty || text.length > 2000 || text.contains('\u0000')) {
      return (status: 'invalid', message: null);
    }
    final result = await rows(
      '''
      INSERT INTO "GroupMessage" (id, "groupId", "authorId", text)
      SELECT @id, g.id, gm."userId", @text $_chatMembership FOR KEY SHARE OF gm
      RETURNING id, text, "createdAt"
    ''',
      {'id': _uuid(), 'groupId': groupId, 'userId': user.id, 'text': text},
    );
    if (result.isEmpty) return (status: 'missing', message: null);
    return (
      status: 'sent',
      message: {
        ...result.first,
        'author': {'id': user.id, 'name': user.name},
      },
    );
  }

  Future<String> createGroup(String userId, Map<String, String> fields) async {
    final name = (fields['name'] ?? '').trim();
    final subject = (fields['subject'] ?? '').trim();
    final description = (fields['description'] ?? '').trim();
    final capacity = int.tryParse(fields['capacity'] ?? '');
    if (name.length < 3 ||
        name.length > 80 ||
        subject.length < 2 ||
        subject.length > 60 ||
        description.length < 10 ||
        description.length > 1000 ||
        capacity == null ||
        capacity < 2 ||
        capacity > 50) {
      return 'invalid';
    }
    final id = _uuid();
    await pool.runTx((tx) async {
      await tx.execute(
        Sql.named('''
        INSERT INTO "LearningGroup" (id, name, description, subject, capacity, "createdAt")
        VALUES (@id, @name, @description, @subject, @capacity, now())
      '''),
        parameters: {
          'id': id,
          'name': name,
          'description': description,
          'subject': subject,
          'capacity': capacity,
        },
      );
      await tx.execute(
        Sql.named('''
        INSERT INTO "GroupMember" ("groupId", "userId", owner) VALUES (@id, @userId, true)
      '''),
        parameters: {'id': id, 'userId': userId},
      );
    });
    return 'created';
  }

  Future<String> changeMembership(
    String userId,
    String groupId,
    bool join,
  ) async {
    if (!_isUuid(groupId)) return 'invalid';
    return pool.runTx((tx) async {
      final groupRows = await tx.execute(
        Sql.named('''
        SELECT capacity FROM "LearningGroup" WHERE id = @id AND "schoolId" IS NULL FOR UPDATE
      '''),
        parameters: {'id': groupId},
      );
      if (groupRows.isEmpty) return 'missing';
      final memberRows = await tx.execute(
        Sql.named('''
        SELECT owner FROM "GroupMember" WHERE "groupId" = @id AND "userId" = @userId
      '''),
        parameters: {'id': groupId, 'userId': userId},
      );
      if (join) {
        if (memberRows.isNotEmpty) return 'join';
        final countRows = await tx.execute(
          Sql.named('''
          SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @id
        '''),
          parameters: {'id': groupId},
        );
        if ((countRows.first.toColumnMap()['members'] as int) >=
            (groupRows.first.toColumnMap()['capacity'] as int))
          return 'full';
        await tx.execute(
          Sql.named('''
          INSERT INTO "GroupMember" ("groupId", "userId", owner) VALUES (@id, @userId, false)
        '''),
          parameters: {'id': groupId, 'userId': userId},
        );
        return 'join';
      }
      if (memberRows.isEmpty) return 'leave';
      if (memberRows.first.toColumnMap()['owner'] == true) return 'owner';
      await tx.execute(
        Sql.named('''
        DELETE FROM "GroupMember" WHERE "groupId" = @id AND "userId" = @userId
      '''),
        parameters: {'id': groupId, 'userId': userId},
      );
      return 'leave';
    });
  }

  // Einladungen gelten nur für öffentliche Lerngruppen; Schulgruppen verwaltet die Schule.
  // Freie Plätze werden erst beim Annehmen geprüft, offene Einladungen reservieren keine Plätze.
  Future<Map<String, dynamic>?> managedPublicGroup(
    String userId,
    String groupId,
  ) async {
    if (!_isUuid(groupId)) return null;
    final result = await rows(
      '''
      SELECT g.id, g.name, g.subject, g.capacity,
        (SELECT count(*)::int FROM "GroupMember" count_member WHERE count_member."groupId" = g.id) AS members
      FROM "LearningGroup" g JOIN "GroupMember" gm ON gm."groupId" = g.id
      WHERE g.id = @groupId AND g."schoolId" IS NULL AND gm."userId" = @userId AND gm.owner = true
    ''',
      {'groupId': groupId, 'userId': userId},
    );
    return result.isEmpty ? null : result.first;
  }

  Future<List<Map<String, dynamic>>> groupInviteCandidates(
    String userId,
    String groupId,
    String query,
  ) async {
    if (await managedPublicGroup(userId, groupId) == null) return [];
    return rows(
      '''
      SELECT u.id, u.name,
        EXISTS (SELECT 1 FROM "GroupInvitation" gi
          WHERE gi."groupId" = @groupId AND gi."inviteeId" = u.id) AS invited
      FROM "User" u
      WHERE u."emailVerified" = true AND u.name ILIKE @pattern
        AND NOT EXISTS (SELECT 1 FROM "GroupMember" gm
          WHERE gm."groupId" = @groupId AND gm."userId" = u.id)
      ORDER BY u.name ASC, u.id ASC
      LIMIT 10
    ''',
      {'groupId': groupId, 'pattern': groupNameSearchPattern(query)},
    );
  }

  Future<String> inviteToGroup(
    String userId,
    String groupId,
    String inviteeId,
  ) async {
    if (!_isUuid(groupId) || inviteeId.isEmpty || inviteeId.length > 128) {
      return 'invalid';
    }
    return pool.runTx((tx) async {
      final groupRows = await tx.execute(
        Sql.named('''
        SELECT g.capacity FROM "LearningGroup" g JOIN "GroupMember" gm
          ON gm."groupId" = g.id AND gm."userId" = @userId AND gm.owner = true
        WHERE g.id = @groupId AND g."schoolId" IS NULL FOR UPDATE OF g
      '''),
        parameters: {'groupId': groupId, 'userId': userId},
      );
      if (groupRows.isEmpty) return 'missing';
      final invitee = await tx.execute(
        Sql.named('''
        SELECT id FROM "User" WHERE id = @inviteeId AND "emailVerified" = true
      '''),
        parameters: {'inviteeId': inviteeId},
      );
      if (invitee.isEmpty) return 'unknown';
      final member = await tx.execute(
        Sql.named('''
        SELECT 1 FROM "GroupMember" WHERE "groupId" = @groupId AND "userId" = @inviteeId
      '''),
        parameters: {'groupId': groupId, 'inviteeId': inviteeId},
      );
      if (member.isNotEmpty) return 'member';
      final count = await tx.execute(
        Sql.named('''
        SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @groupId
      '''),
        parameters: {'groupId': groupId},
      );
      if ((count.first.toColumnMap()['members'] as int) >=
          (groupRows.first.toColumnMap()['capacity'] as int))
        return 'full';
      final inserted = await tx.execute(
        Sql.named('''
        INSERT INTO "GroupInvitation" (id, "groupId", "inviteeId", "inviterId")
        VALUES (@id, @groupId, @inviteeId, @userId)
        ON CONFLICT ("groupId", "inviteeId") DO NOTHING
        RETURNING id
      '''),
        parameters: {
          'id': _uuid(),
          'groupId': groupId,
          'inviteeId': inviteeId,
          'userId': userId,
        },
      );
      return inserted.isEmpty ? 'duplicate' : 'invited';
    });
  }

  Future<List<Map<String, dynamic>>> groupInvitations(String userId) => rows(
    '''
    SELECT gi.id, g.id AS "groupId", g.name AS "groupName", g.subject,
      inviter.name AS "inviterName", gi."createdAt"
    FROM "GroupInvitation" gi
    JOIN "LearningGroup" g ON g.id = gi."groupId" AND g."schoolId" IS NULL
    JOIN "User" inviter ON inviter.id = gi."inviterId"
    WHERE gi."inviteeId" = @userId
    ORDER BY gi."createdAt" DESC, gi.id DESC
    LIMIT 50
  ''',
    {'userId': userId},
  );

  Future<String> respondToGroupInvitation(
    String userId,
    String invitationId,
    bool accept,
  ) async {
    if (!_isUuid(invitationId)) return 'invalid';
    return pool.runTx((tx) async {
      final invitations = await tx.execute(
        Sql.named('''
        SELECT "groupId" FROM "GroupInvitation"
        WHERE id = @id AND "inviteeId" = @userId FOR UPDATE
      '''),
        parameters: {'id': invitationId, 'userId': userId},
      );
      if (invitations.isEmpty) return 'missing';
      final groupId = invitations.first.toColumnMap()['groupId'] as String;
      if (!accept) {
        await tx.execute(
          Sql.named('DELETE FROM "GroupInvitation" WHERE id = @id'),
          parameters: {'id': invitationId},
        );
        return 'declined';
      }
      final groupRows = await tx.execute(
        Sql.named('''
        SELECT capacity FROM "LearningGroup"
        WHERE id = @groupId AND "schoolId" IS NULL FOR UPDATE
      '''),
        parameters: {'groupId': groupId},
      );
      if (groupRows.isEmpty) {
        await tx.execute(
          Sql.named('DELETE FROM "GroupInvitation" WHERE id = @id'),
          parameters: {'id': invitationId},
        );
        return 'missing';
      }
      final member = await tx.execute(
        Sql.named('''
        SELECT 1 FROM "GroupMember" WHERE "groupId" = @groupId AND "userId" = @userId
      '''),
        parameters: {'groupId': groupId, 'userId': userId},
      );
      if (member.isEmpty) {
        final count = await tx.execute(
          Sql.named('''
          SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @groupId
        '''),
          parameters: {'groupId': groupId},
        );
        if ((count.first.toColumnMap()['members'] as int) >=
            (groupRows.first.toColumnMap()['capacity'] as int))
          return 'full';
        await tx.execute(
          Sql.named('''
          INSERT INTO "GroupMember" ("groupId", "userId", owner) VALUES (@groupId, @userId, false)
        '''),
          parameters: {'groupId': groupId, 'userId': userId},
        );
      }
      await tx.execute(
        Sql.named('DELETE FROM "GroupInvitation" WHERE id = @id'),
        parameters: {'id': invitationId},
      );
      return 'joined';
    });
  }

  /// Gibt den Klartext-Link nur einmal zurück; gespeichert wird der Digest.
  Future<String?> createGroupInviteLink(String userId, String groupId) async {
    if (!_isUuid(groupId)) return null;
    final token = _randomToken(32);
    final inserted = await rows(
      '''
      INSERT INTO "GroupInviteLink" (id, "groupId", "creatorId", digest)
      SELECT @id, g.id, gm."userId", @digest FROM "LearningGroup" g
        JOIN "GroupMember" gm ON gm."groupId" = g.id AND gm."userId" = @userId AND gm.owner = true
      WHERE g.id = @groupId AND g."schoolId" IS NULL
      RETURNING id
    ''',
      {
        'id': _uuid(),
        'digest': groupInviteDigest(token),
        'userId': userId,
        'groupId': groupId,
      },
    );
    return inserted.isEmpty ? null : token;
  }

  Future<List<Map<String, dynamic>>> groupInviteLinks(
    String userId,
    String groupId,
  ) async {
    if (!_isUuid(groupId)) return [];
    return rows(
      '''
      SELECT l.id, l."createdAt" FROM "GroupInviteLink" l
        JOIN "GroupMember" gm ON gm."groupId" = l."groupId"
          AND gm."userId" = @userId AND gm.owner = true
      WHERE l."groupId" = @groupId AND l."usedAt" IS NULL AND l."revokedAt" IS NULL
      ORDER BY l."createdAt" DESC, l.id DESC
      LIMIT 50
    ''',
      {'userId': userId, 'groupId': groupId},
    );
  }

  Future<String> revokeGroupInviteLink(String userId, String linkId) async {
    if (!_isUuid(linkId)) return 'invalid';
    final result = await rows(
      '''
      UPDATE "GroupInviteLink" l SET "revokedAt" = now()
      FROM "GroupMember" gm
      WHERE l.id = @linkId AND gm."groupId" = l."groupId"
        AND gm."userId" = @userId AND gm.owner = true
        AND l."usedAt" IS NULL AND l."revokedAt" IS NULL
      RETURNING l.id
    ''',
      {'linkId': linkId, 'userId': userId},
    );
    return result.isEmpty ? 'missing' : 'revoked';
  }

  Future<Map<String, dynamic>?> groupInviteLinkPreview(
    String userId,
    String token,
  ) async {
    if (!groupInviteTokenValid(token)) return null;
    final result = await rows(
      '''
      SELECT g.id, g.name, g.subject, g.capacity,
        (SELECT count(*)::int FROM "GroupMember" count_member WHERE count_member."groupId" = g.id) AS members,
        EXISTS (SELECT 1 FROM "GroupMember" gm WHERE gm."groupId" = g.id AND gm."userId" = @userId) AS joined
      FROM "GroupInviteLink" l JOIN "LearningGroup" g ON g.id = l."groupId" AND g."schoolId" IS NULL
      WHERE l.digest = @digest AND l."usedAt" IS NULL AND l."revokedAt" IS NULL
    ''',
      {'userId': userId, 'digest': groupInviteDigest(token)},
    );
    return result.isEmpty ? null : result.first;
  }

  /// Ein Link wird nur bei tatsächlichem Beitritt verbraucht; bei Mitgliedschaft oder vollem Kurs bleibt er offen.
  Future<String> redeemGroupInviteLink(String userId, String token) async {
    if (!groupInviteTokenValid(token)) return 'invalid';
    return pool.runTx((tx) async {
      final links = await tx.execute(
        Sql.named('''
        SELECT l.id, l."groupId" FROM "GroupInviteLink" l
          JOIN "LearningGroup" g ON g.id = l."groupId" AND g."schoolId" IS NULL
        WHERE l.digest = @digest AND l."usedAt" IS NULL AND l."revokedAt" IS NULL
        FOR UPDATE OF l
      '''),
        parameters: {'digest': groupInviteDigest(token)},
      );
      if (links.isEmpty) return 'invalid';
      final link = links.first.toColumnMap();
      final linkId = link['id'] as String;
      final groupId = link['groupId'] as String;
      final groupRows = await tx.execute(
        Sql.named('''
        SELECT capacity FROM "LearningGroup" WHERE id = @groupId FOR UPDATE
      '''),
        parameters: {'groupId': groupId},
      );
      if (groupRows.isEmpty) return 'invalid';
      final member = await tx.execute(
        Sql.named('''
        SELECT 1 FROM "GroupMember" WHERE "groupId" = @groupId AND "userId" = @userId
      '''),
        parameters: {'groupId': groupId, 'userId': userId},
      );
      if (member.isNotEmpty) return 'member';
      final count = await tx.execute(
        Sql.named('''
        SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @groupId
      '''),
        parameters: {'groupId': groupId},
      );
      if ((count.first.toColumnMap()['members'] as int) >=
          (groupRows.first.toColumnMap()['capacity'] as int))
        return 'full';
      await tx.execute(
        Sql.named('''
        INSERT INTO "GroupMember" ("groupId", "userId", owner) VALUES (@groupId, @userId, false)
      '''),
        parameters: {'groupId': groupId, 'userId': userId},
      );
      await tx.execute(
        Sql.named('''
        UPDATE "GroupInviteLink" SET "usedAt" = now(), "usedById" = @userId WHERE id = @id
      '''),
        parameters: {'id': linkId, 'userId': userId},
      );
      return 'joined';
    });
  }

  Future<String> editGroup(String userId, Map<String, String> fields) async {
    final id = fields['id'] ?? '';
    final name = (fields['name'] ?? '').trim();
    final subject = (fields['subject'] ?? '').trim();
    final description = (fields['description'] ?? '').trim();
    final capacity = int.tryParse(fields['capacity'] ?? '');
    if (!_isUuid(id) ||
        name.length < 3 ||
        name.length > 80 ||
        subject.length < 2 ||
        subject.length > 60 ||
        description.length < 10 ||
        description.length > 1000 ||
        capacity == null ||
        capacity < 2 ||
        capacity > 50) {
      return 'invalid';
    }
    return pool.runTx((tx) async {
      final groupRows = await tx.execute(
        Sql.named('''
        SELECT g.id FROM "LearningGroup" g JOIN "GroupMember" gm
          ON gm."groupId" = g.id AND gm."userId" = @userId AND gm.owner = true
        WHERE g.id = @id AND g."schoolId" IS NULL FOR UPDATE OF g
      '''),
        parameters: {'id': id, 'userId': userId},
      );
      if (groupRows.isEmpty) return 'missing';
      final countRows = await tx.execute(
        Sql.named('''
        SELECT count(*)::int AS members FROM "GroupMember" WHERE "groupId" = @id
      '''),
        parameters: {'id': id},
      );
      if (capacity < (countRows.first.toColumnMap()['members'] as int))
        return 'capacity';
      await tx.execute(
        Sql.named('''
        UPDATE "LearningGroup" SET name = @name, subject = @subject,
          description = @description, capacity = @capacity WHERE id = @id
      '''),
        parameters: {
          'id': id,
          'name': name,
          'subject': subject,
          'description': description,
          'capacity': capacity,
        },
      );
      return 'edited';
    });
  }

  Future<String> deleteGroup(String userId, String id) async {
    if (!_isUuid(id)) return 'invalid';
    final result = await rows(
      '''
      DELETE FROM "LearningGroup" g WHERE g.id = @id AND g."schoolId" IS NULL AND EXISTS
        (SELECT 1 FROM "GroupMember" gm WHERE gm."groupId" = g.id AND gm."userId" = @userId AND gm.owner = true)
      RETURNING g.id
    ''',
      {'id': id, 'userId': userId},
    );
    return result.isEmpty ? 'missing' : 'deleted';
  }

  Future<List<Map<String, dynamic>>> rooms(String query) => rows(
    '''
    SELECT r.id, r.name, r.location, r.capacity, r.access, p.name AS "providerName"
    FROM "Room" r JOIN "RoomProvider" p ON p.id = r."providerId"
    WHERE r.active = true AND p.verified = true AND
      (cast(@query as text) = '' OR r.name ILIKE '%' || @query || '%' OR r.location ILIKE '%' || @query || '%')
    ORDER BY r.name ASC, r.id ASC LIMIT 50
  ''',
    {'query': query},
  );

  Future<List<Map<String, dynamic>>> apiRooms(String query) async {
    final visible = await rooms(query);
    final result = <Map<String, dynamic>>[];
    for (final room in visible) {
      final slots = await rows(
        '''
        SELECT DISTINCT slot AS start, slot + interval '1 hour' AS "end"
        FROM "RoomAvailability" a
        CROSS JOIN LATERAL generate_series(
          a.start, a."end" - interval '1 hour', interval '1 hour') slot
        WHERE a."roomId" = @roomId AND slot > now() AND
          slot <= now() + interval '60 days' AND NOT EXISTS (
            SELECT 1 FROM "RoomBooking" b
            WHERE b."roomId" = a."roomId" AND b.status IN ('CONFIRMED', 'HELD')
              AND b.start < slot + interval '1 hour' AND b."end" > slot
          )
        ORDER BY start LIMIT 500
      ''',
        {'roomId': room['id']},
      );
      result.add({
        'id': room['id'],
        'name': room['name'],
        'location': room['location'],
        'capacity': room['capacity'],
        'access': room['access'],
        'provider': {'name': room['providerName']},
        'availability': slots,
      });
    }
    return result;
  }

  Future<Map<String, dynamic>?> apiRoom(String id) async {
    if (!_isUuid(id)) return null;
    final visible = await rows(
      '''
      SELECT r.id, r.name, r.location, r.capacity, r.access, p.name AS "providerName"
      FROM "Room" r JOIN "RoomProvider" p ON p.id = r."providerId"
      WHERE r.id = @id AND r.active = true AND p.verified = true LIMIT 1
    ''',
      {'id': id},
    );
    if (visible.isEmpty) return null;
    final room = visible.first;
    final slots = await rows(
      '''
      SELECT start, "end" FROM "RoomAvailability"
      WHERE "roomId" = @id AND "end" > now() ORDER BY start, id
    ''',
      {'id': id},
    );
    return {
      'id': room['id'],
      'name': room['name'],
      'location': room['location'],
      'capacity': room['capacity'],
      'access': room['access'],
      'provider': {'name': room['providerName']},
      'availability': slots,
    };
  }

  Future<List<Map<String, dynamic>>> apiBookings(String userId, [String? id]) =>
      rows(
        '''
    SELECT id, number, "roomId", "roomName", "providerName", location, access,
      start, "end", attendees, cast(status as text) AS status
    FROM "RoomBooking" WHERE "userId" = @userId
      AND (cast(@id as text) IS NULL OR id = @id)
    ORDER BY start DESC LIMIT 50
  ''',
        {'userId': userId, 'id': id},
      );

  Future<Map<String, dynamic>?> apiBookingByKey(
    String userId,
    String requestKey,
  ) async {
    final result = await rows(
      '''
      SELECT id, number, "roomId", "roomName", "providerName", location, access,
        start, "end", attendees, cast(status as text) AS status
      FROM "RoomBooking" WHERE "userId" = @userId AND "requestKey" = @requestKey
    ''',
      {'userId': userId, 'requestKey': requestKey},
    );
    return result.isEmpty ? null : result.first;
  }

  Future<List<Map<String, dynamic>>> windows(String roomId) => rows(
    '''
    SELECT start, "end",
      to_char(start AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "startLocal",
      to_char("end" AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "endLocal"
    FROM "RoomAvailability"
    WHERE "roomId" = @roomId AND "end" > now() ORDER BY start ASC, id ASC
  ''',
    {'roomId': roomId},
  );

  Future<List<Map<String, dynamic>>> bookingOptions(String roomId) => rows(
    '''
    SELECT slot AS start,
      to_char(slot AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS label
    FROM "RoomAvailability" a
    CROSS JOIN LATERAL generate_series(a.start, a."end" - interval '15 minutes', interval '15 minutes') slot
    WHERE a."roomId" = @roomId AND slot > now() AND slot <= now() + interval '60 days'
    ORDER BY slot ASC LIMIT 500
  ''',
    {'roomId': roomId},
  );

  Future<List<Map<String, dynamic>>> bookings(
    String userId, {
    bool calendar = false,
  }) => rows(
    '''
    SELECT b.id, b.number, b."roomName", b."providerName", b.location, b.access,
      b.start, b."end", b.attendees, cast(b.status as text) AS status,
      to_char(b.start AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "startLocal",
      to_char(b."end" AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS "endLocal"
    FROM "RoomBooking" b
    WHERE b."userId" = @userId
      AND (cast(@calendar as boolean) = false OR (b.status = 'CONFIRMED' AND EXISTS
        (SELECT 1 FROM "CalendarEvent" e WHERE e."bookingId" = b.id)))
    ORDER BY CASE WHEN cast(@calendar as boolean) THEN b.start END ASC,
      CASE WHEN NOT cast(@calendar as boolean) THEN b.start END DESC LIMIT 50
  ''',
    {'userId': userId, 'calendar': calendar},
  );

  Future<List<Map<String, dynamic>>> calendarEvents(String userId) => rows(
    '''
    SELECT e.id, b.start, b."end", b."roomName", b.location, b."createdAt"
    FROM "CalendarEvent" e JOIN "RoomBooking" b ON b.id = e."bookingId"
    WHERE b."userId" = @userId AND b.status = 'CONFIRMED' ORDER BY b.start ASC
  ''',
    {'userId': userId},
  );

  Future<String> reserveRoom(
    String userId,
    Map<String, String> fields,
    String language,
  ) async {
    final roomId = fields['roomId'] ?? '';
    final requestKey = fields['requestKey'] ?? '';
    final start = DateTime.tryParse(fields['start'] ?? '')?.toUtc();
    final minutes = int.tryParse(fields['duration'] ?? '');
    final attendees = int.tryParse(fields['attendees'] ?? '');
    if (!_isUuid(roomId) ||
        !_isUuid(requestKey) ||
        start == null ||
        minutes == null ||
        minutes < 15 ||
        minutes > 120 ||
        attendees == null ||
        attendees < 1 ||
        attendees > 100) {
      return 'invalid_booking';
    }
    final end = start.add(Duration(minutes: minutes));
    return pool.runTx((tx) async {
      await tx.execute(
        Sql.named('SELECT id FROM "User" WHERE id = @userId FOR UPDATE'),
        parameters: {'userId': userId},
      );
      final previous = await tx.execute(
        Sql.named('''
        SELECT "roomId", start, "end", attendees FROM "RoomBooking"
        WHERE "userId" = @userId AND "requestKey" = @requestKey
      '''),
        parameters: {'userId': userId, 'requestKey': requestKey},
      );
      if (previous.isNotEmpty) {
        final item = previous.first.toColumnMap();
        return item['roomId'] == roomId &&
                item['attendees'] == attendees &&
                (item['start'] as DateTime).isAtSameMomentAs(start) &&
                (item['end'] as DateTime).isAtSameMomentAs(end)
            ? 'created'
            : 'idempotency_conflict';
      }
      final now = DateTime.now().toUtc();
      if (!start.isAfter(now) ||
          start.isAfter(now.add(const Duration(days: 60)))) {
        return 'outside_booking_window';
      }
      final limit = await tx.execute(
        Sql.named('''
        SELECT count(*)::int AS count FROM "RoomBooking"
        WHERE "userId" = @userId AND status = 'CONFIRMED' AND "end" > now()
      '''),
        parameters: {'userId': userId},
      );
      if ((limit.first.toColumnMap()['count'] as int) >= 3)
        return 'booking_limit';
      final roomRows = await tx.execute(
        Sql.named('''
        SELECT r.id, r.name, r.location, r.capacity, r.access, p.name AS "providerName"
        FROM "Room" r JOIN "RoomProvider" p ON p.id = r."providerId"
        WHERE r.id = @roomId AND r.active = true AND p.verified = true FOR UPDATE OF r
      '''),
        parameters: {'roomId': roomId},
      );
      if (roomRows.isEmpty) return 'room_not_found';
      final room = roomRows.first.toColumnMap();
      if (attendees > (room['capacity'] as int)) return 'room_unavailable';
      final availability = await tx.execute(
        Sql.named('''
        SELECT id FROM "RoomAvailability" WHERE "roomId" = @roomId
          AND start <= @start AND "end" >= @end LIMIT 1
      '''),
        parameters: {'roomId': roomId, 'start': start, 'end': end},
      );
      if (availability.isEmpty) return 'room_unavailable';
      final overlap = await tx.execute(
        Sql.named('''
        SELECT id FROM "RoomBooking" WHERE "roomId" = @roomId
          AND status IN ('CONFIRMED', 'HELD') AND start < @end AND "end" > @start LIMIT 1
      '''),
        parameters: {'roomId': roomId, 'start': start, 'end': end},
      );
      if (overlap.isNotEmpty) return 'room_unavailable';
      final bookingId = _uuid();
      await tx.execute(
        Sql.named('''
        INSERT INTO "RoomBooking" (id, number, "userId", "roomId", "requestKey", start, "end",
          attendees, status, "createdAt", "roomName", "providerName", location, access)
        VALUES (@id, @number, @userId, @roomId, @requestKey, @start, @end,
          @attendees, 'CONFIRMED', now(), @roomName, @providerName, @location, @access)
      '''),
        parameters: {
          'id': bookingId,
          'number': _uuid(),
          'userId': userId,
          'roomId': roomId,
          'requestKey': requestKey,
          'start': start,
          'end': end,
          'attendees': attendees,
          'roomName': room['name'],
          'providerName': room['providerName'],
          'location': room['location'],
          'access': room['access'],
        },
      );
      await tx.execute(
        Sql.named('''
        INSERT INTO "CalendarEvent" (id, "bookingId") VALUES (@id, @bookingId)
      '''),
        parameters: {'id': _uuid(), 'bookingId': bookingId},
      );
      await tx.execute(
        Sql.named('''
        INSERT INTO "BookingMail" ("bookingId", language, "dueAt", attempts)
        VALUES (@bookingId, @language, now(), 0)
      '''),
        parameters: {'bookingId': bookingId, 'language': language},
      );
      return 'created';
    });
  }

  Future<String> cancelBooking(String userId, String id) async {
    if (!_isUuid(id)) return 'invalid_booking';
    return pool.runTx((tx) async {
      final changed = await tx.execute(
        Sql.named('''
        UPDATE "RoomBooking" SET status = 'CANCELLED' WHERE id = @id AND "userId" = @userId
          AND status = 'CONFIRMED' AND start > now() RETURNING id
      '''),
        parameters: {'id': id, 'userId': userId},
      );
      if (changed.isEmpty) {
        final existing = await tx.execute(
          Sql.named('''
          SELECT cast(status as text) AS status FROM "RoomBooking" WHERE id = @id AND "userId" = @userId
        '''),
          parameters: {'id': id, 'userId': userId},
        );
        if (existing.isEmpty) return 'booking_not_found';
        return existing.first.toColumnMap()['status'] == 'CANCELLED'
            ? 'cancelled'
            : 'booking_not_cancellable';
      }
      await tx.execute(
        Sql.named('DELETE FROM "CalendarEvent" WHERE "bookingId" = @id'),
        parameters: {'id': id},
      );
      await tx.execute(
        Sql.named('''
        DELETE FROM "BookingMail" WHERE "bookingId" = @id AND "sentAt" IS NULL
      '''),
        parameters: {'id': id},
      );
      return 'cancelled';
    });
  }

  Future<void> close() => pool.close();
}

String databasePoolUrl(String value) {
  final uri = Uri.parse(value);
  if ({'127.0.0.1', 'localhost', '::1'}.contains(uri.host) &&
      !uri.queryParameters.containsKey('sslmode')) {
    return '$value${uri.hasQuery ? '&' : '?'}sslmode=disable';
  }
  return value;
}

bool _constantTimeEqual(String left, String right) {
  final a = utf8.encode(left);
  final b = utf8.encode(right);
  var mismatch = a.length ^ b.length;
  for (var i = 0; i < max(a.length, b.length); i++) {
    mismatch |= (i < a.length ? a[i] : 0) ^ (i < b.length ? b[i] : 0);
  }
  return mismatch == 0;
}

String _randomToken(int length) {
  final random = Random.secure();
  final bytes = List<int>.generate(length, (_) => random.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

String _uuid() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

bool _isUuid(String value) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(value);

String newRequestKey() => _uuid();

bool _validEmail(String value) =>
    value.length <= 254 &&
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value);
