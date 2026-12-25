import 'dart:io';
import 'dart:math';
import 'dart:convert';

import 'package:postgres/postgres.dart';
import 'package:crypto/crypto.dart';

import 'data.dart';
import 'site.dart';

const classroomBaseHost = 'klassen.benconnect.cyou';
const classroomReservedSlugs = {
  'admin',
  'api',
  'dashboard',
  'login',
  'auth',
  'www',
  'support',
  'mail',
  'status',
  'system',
  'root',
  'assets',
  'static',
  'cdn',
};

String? classroomSlugError(String slug) {
  if (slug.length < 2 ||
      slug.length > 63 ||
      !RegExp(r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])$').hasMatch(slug)) {
    return 'invalid';
  }
  return classroomReservedSlugs.contains(slug) ? 'reserved' : null;
}

String? classroomSlugFromHost(String host) {
  final suffix = '.$classroomBaseHost';
  if (!host.endsWith(suffix)) return null;
  final slug = host.substring(0, host.length - suffix.length);
  return classroomSlugError(slug) == null ? slug : null;
}

String classroomUrl(String slug) => 'https://$slug.$classroomBaseHost';

String? safeClassroomPath(String? path) {
  if (path == null ||
      path.length > 200 ||
      !path.startsWith('/') ||
      path.startsWith('//') ||
      path.contains('\\') ||
      path.contains('#') ||
      path.codeUnits.any((unit) => unit < 32 || unit == 127))
    return null;
  final uri = Uri.tryParse(path);
  if (uri == null || uri.hasAuthority || uri.scheme.isNotEmpty) return null;
  if (uri.path == '/dashboard' ||
      uri.path == '/abgabe' ||
      uri.path == '/hausaufgaben' ||
      uri.path.startsWith('/hausaufgaben/'))
    return uri.toString();
  return null;
}

String _classroomToken() => base64Url
    .encode(List<int>.generate(32, (_) => Random.secure().nextInt(256)))
    .replaceAll('=', '');

String newClassroomState() => _classroomToken();

String _classroomUuid() {
  final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

const classroomTemplates = {'pinnwand', 'liste', 'raster'};
const classroomCardTypes = {
  'welcome',
  'announcements',
  'assignments',
  'note',
  'link',
  'api',
};
const classroomModuleTypes = {'welcome', 'announcements', 'assignments'};
const classroomApiMethods = {'GET', 'POST', 'PUT', 'PATCH', 'DELETE'};
const classroomMaxCards = 20;
const classroomMaxLayoutLength = 60000;

/// Nur https-Adressen ohne Zugangsdaten sind als Link- oder API-Karte erlaubt.
Uri? classroomHttpsUri(String value) {
  if (value.isEmpty || value.length > 500) return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

/// Prüft eine Pinnwand-Konfiguration aus dem Editor. Akzeptiert das aktuelle
/// Format `{template, cards}` und das ältere Listenformat. Gibt null zurück,
/// wenn etwas ungültig ist.
Map<String, dynamic>? normalizeClassroomLayout(Object? decoded) {
  var template = 'pinnwand';
  List<dynamic> cards;
  if (decoded is List) {
    cards = decoded;
  } else if (decoded is Map && decoded['cards'] is List) {
    final requested = decoded['template'];
    if (requested is! String || !classroomTemplates.contains(requested)) {
      return null;
    }
    template = requested;
    cards = decoded['cards'] as List<dynamic>;
  } else {
    return null;
  }
  if (cards.length > classroomMaxCards) return null;

  final normalized = <Map<String, dynamic>>[];
  final usedModules = <String>{};
  for (final item in cards) {
    if (item is! Map || item['visible'] is! bool) return null;
    final type = item['type'];
    if (type is! String || !classroomCardTypes.contains(type)) return null;
    if (classroomModuleTypes.contains(type)) {
      if (!usedModules.add(type)) return null;
      normalized.add({'type': type, 'visible': item['visible']});
      continue;
    }
    final title = (item['title'] ?? '').toString().trim();
    final body = (item['body'] ?? '').toString().trim();
    if (title.isEmpty || title.length > 100 || body.length > 2000) return null;
    final card = <String, dynamic>{
      'type': type,
      'visible': item['visible'],
      'title': title,
      'body': body,
    };
    if (type == 'link' || type == 'api') {
      final uri = classroomHttpsUri((item['url'] ?? '').toString().trim());
      if (uri == null) return null;
      card['url'] = uri.toString();
    }
    if (type == 'api') {
      final method = (item['method'] ?? 'GET').toString().toUpperCase();
      if (!classroomApiMethods.contains(method)) return null;
      card['method'] = method;
    }
    normalized.add(card);
  }
  return {'template': template, 'cards': normalized};
}

/// Liest die gespeicherte Konfiguration; fällt bei Altdaten auf die
/// Standardvorlage zurück, damit Seiten nie fehlschlagen.
Map<String, dynamic> parseStoredClassroomLayout(String stored) {
  try {
    final normalized = normalizeClassroomLayout(jsonDecode(stored));
    if (normalized != null) return normalized;
  } catch (_) {}
  return {
    'template': 'pinnwand',
    'cards': [
      {'type': 'welcome', 'visible': true},
      {'type': 'announcements', 'visible': true},
      {'type': 'assignments', 'visible': true},
    ],
  };
}

extension ClassroomData on DataStore {
  Future<String> createClassroomAuthCode(
    String slug,
    String userId,
    String state,
  ) async {
    if (classroomSlugError(slug) != null ||
        !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(state))
      return '';
    final code = _classroomToken();
    await rows('DELETE FROM "ClassroomAuthCode" WHERE "expiresAt" < now()');
    final inserted = await rows(
      '''
      INSERT INTO "ClassroomAuthCode" (digest, slug, "userId", state, "expiresAt")
      SELECT @digest, @slug, @userId, @state, now() + interval '2 minutes'
      WHERE EXISTS (SELECT 1 FROM "Classroom" WHERE slug = @slug AND status = 'ACTIVE')
      RETURNING digest
    ''',
      {
        'digest': sha256.convert(utf8.encode(code)).toString(),
        'slug': slug,
        'userId': userId,
        'state': state,
      },
    );
    return inserted.isEmpty ? '' : code;
  }

  Future<bool> consumeClassroomAuthCode(
    String slug,
    String code,
    String state,
    HttpResponse response,
  ) async {
    if (classroomSlugError(slug) != null ||
        !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(code) ||
        !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(state))
      return false;
    final digest = sha256.convert(utf8.encode(code)).toString();
    final userId = await pool.runTx((tx) async {
      final result = await tx.execute(
        Sql.named('''
        DELETE FROM "ClassroomAuthCode" WHERE digest = @digest AND slug = @slug
          AND state = @state AND "expiresAt" > now() RETURNING "userId"
      '''),
        parameters: {'digest': digest, 'slug': slug, 'state': state},
      );
      if (result.isEmpty) return null;
      final userId = result.first.toColumnMap()['userId'] as String;
      await tx.execute(
        Sql.named('''
        INSERT INTO "Session" (id, token, "expiresAt", "createdAt", "updatedAt", "userId")
        VALUES (@id, @token, now() + interval '7 days', now(), now(), @userId)
      '''),
        parameters: {'id': _classroomUuid(), 'token': digest, 'userId': userId},
      );
      return userId;
    });
    if (userId == null) return false;
    final signature = base64.encode(
      Hmac(sha256, utf8.encode(authSecret)).convert(utf8.encode(digest)).bytes,
    );
    response.cookies.add(
      Cookie(
          '__Host-benconnect-classroom',
          Uri.encodeComponent('$digest.$signature'),
        )
        ..path = '/'
        ..httpOnly = true
        ..secure = true
        ..sameSite = SameSite.lax
        ..maxAge = 7 * 24 * 60 * 60,
    );
    return true;
  }

  Future<bool> classroomSlugAvailable(String slug) async {
    if (classroomSlugError(slug) != null) return false;
    final found = await rows(
      '''
      SELECT 1 FROM "Classroom" WHERE slug = @slug
      UNION ALL SELECT 1 FROM "ClassroomSlugHistory" WHERE slug = @slug LIMIT 1
    ''',
      {'slug': slug},
    );
    return found.isEmpty;
  }

  Future<List<String>> classroomSlugSuggestions(String slug) async {
    if (classroomSlugError(slug) != null || await classroomSlugAvailable(slug))
      return [];
    final suggestions = <String>[];
    for (var number = 2; number <= 9 && suggestions.length < 3; number++) {
      final prefix = slug.length > 61
          ? slug.substring(0, 61).replaceFirst(RegExp(r'-$'), '')
          : slug;
      final candidate = '$prefix-$number';
      if (await classroomSlugAvailable(candidate)) suggestions.add(candidate);
    }
    return suggestions;
  }

  Future<List<Map<String, dynamic>>> classroomSchools(String userId) => rows(
    '''
    SELECT s.id, s.name FROM "School" s
    JOIN "SchoolMember" sm ON sm."schoolId" = s.id
    JOIN "User" u ON u.id = sm."userId"
    WHERE sm."userId" = @userId AND sm.role IN ('ADMIN', 'TEACHER')
      AND u."emailVerified" = true
    ORDER BY s.name LIMIT 100
  ''',
    {'userId': userId},
  );

  Future<List<Map<String, dynamic>>> myClassrooms(String userId) => rows(
    '''
    SELECT c.id, c.slug, c.name, s.name AS "schoolName", c."schoolYear",
      cast(c.status AS text) AS status, cast(cm.role AS text) AS role
    FROM "ClassroomMember" cm JOIN "Classroom" c ON c.id = cm."classroomId"
    JOIN "School" s ON s.id = c."schoolId"
    WHERE cm."userId" = @userId AND EXISTS
      (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
        AND sm."userId" = @userId)
    ORDER BY c."createdAt" DESC LIMIT 100
  ''',
    {'userId': userId},
  );

  Future<String> createClassroom(
    String userId,
    Map<String, String> fields,
  ) async {
    final slug = (fields['slug'] ?? '').trim();
    final name = (fields['name'] ?? '').trim();
    final schoolId = fields['schoolId'] ?? '';
    final year = (fields['schoolYear'] ?? '').trim();
    final grade = (fields['grade'] ?? '').trim();
    final description = (fields['description'] ?? '').trim();
    final welcome = (fields['welcomeText'] ?? '').trim();
    final color = fields['accentColor'] ?? '#2563eb';
    if (classroomSlugError(slug) != null ||
        name.length < 3 ||
        name.length > 100 ||
        schoolId.length > 128 ||
        year.length > 30 ||
        grade.length > 30 ||
        description.length > 1000 ||
        welcome.length > 1000 ||
        !RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(color))
      return 'invalid';
    try {
      return await pool.runTx((tx) async {
        await tx.execute(
          Sql.named('SELECT pg_advisory_xact_lock(hashtext(@slug))'),
          parameters: {'slug': slug},
        );
        final eligible = await tx.execute(
          Sql.named('''
          SELECT 1 FROM "SchoolMember" sm JOIN "User" u ON u.id = sm."userId"
          WHERE sm."schoolId" = @schoolId AND sm."userId" = @userId
            AND sm.role IN ('ADMIN', 'TEACHER') AND u."emailVerified" = true LIMIT 1
        '''),
          parameters: {'schoolId': schoolId, 'userId': userId},
        );
        if (eligible.isEmpty) return 'forbidden';
        final taken = await tx.execute(
          Sql.named('''
          SELECT 1 FROM "Classroom" WHERE slug = @slug
          UNION ALL SELECT 1 FROM "ClassroomSlugHistory" WHERE slug = @slug LIMIT 1
        '''),
          parameters: {'slug': slug},
        );
        if (taken.isNotEmpty) return 'taken';
        final id = _classroomUuid();
        await tx.execute(
          Sql.named('''
          INSERT INTO "Classroom" (id, slug, name, description, "welcomeText", "schoolYear",
            grade, "accentColor", "schoolId", "ownerId", "updatedAt")
          VALUES (@id, @slug, @name, @description, @welcome, @year, @grade,
            @color, @schoolId, @userId, now())
        '''),
          parameters: {
            'id': id,
            'slug': slug,
            'name': name,
            'description': description,
            'welcome': welcome,
            'year': year,
            'grade': grade,
            'color': color,
            'schoolId': schoolId,
            'userId': userId,
          },
        );
        await tx.execute(
          Sql.named('''
          INSERT INTO "ClassroomMember" ("classroomId", "userId", role)
          VALUES (@id, @userId, 'OWNER')
        '''),
          parameters: {'id': id, 'userId': userId},
        );
        await tx.execute(
          Sql.named('''
          INSERT INTO "ClassroomSlugHistory" (slug, "classroomId") VALUES (@slug, @id)
        '''),
          parameters: {'slug': slug, 'id': id},
        );
        return slug;
      });
    } on ServerException catch (error) {
      if (error.code == '23505') return 'taken';
      rethrow;
    }
  }

  Future<String> updateClassroom(
    String userId,
    Map<String, String> fields,
  ) async {
    final id = fields['classroomId'] ?? '';
    final intent = fields['intent'] ?? '';
    final slug = (fields['slug'] ?? '').trim();
    if (id.length > 128 ||
        !{'rename', 'archive', 'restore', 'disable'}.contains(intent) ||
        intent == 'rename' && classroomSlugError(slug) != null)
      return 'invalid';
    return pool.runTx((tx) async {
      if (intent == 'rename') {
        await tx.execute(
          Sql.named('SELECT pg_advisory_xact_lock(hashtext(@slug))'),
          parameters: {'slug': slug},
        );
      }
      final owned = await tx.execute(
        Sql.named('''
        SELECT c.slug, cast(c.status AS text) AS status FROM "Classroom" c
        WHERE c.id = @id AND c."ownerId" = @userId
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm JOIN "User" u ON u.id = sm."userId"
            WHERE sm."schoolId" = c."schoolId" AND sm."userId" = @userId
              AND sm.role IN ('ADMIN', 'TEACHER') AND u."emailVerified" = true)
        FOR UPDATE
      '''),
        parameters: {'id': id, 'userId': userId},
      );
      if (owned.isEmpty) return 'forbidden';
      if (intent == 'rename') {
        final old = owned.first.toColumnMap()['slug'] as String;
        if (old == slug) return 'saved';
        final taken = await tx.execute(
          Sql.named('''
          SELECT 1 FROM "Classroom" WHERE slug = @slug
          UNION ALL SELECT 1 FROM "ClassroomSlugHistory" WHERE slug = @slug LIMIT 1
        '''),
          parameters: {'slug': slug},
        );
        if (taken.isNotEmpty) return 'taken';
        await tx.execute(
          Sql.named('''
          UPDATE "Classroom" SET slug = @slug, "updatedAt" = now() WHERE id = @id
        '''),
          parameters: {'slug': slug, 'id': id},
        );
        await tx.execute(
          Sql.named('''
          INSERT INTO "ClassroomSlugHistory" (slug, "classroomId") VALUES (@slug, @id)
        '''),
          parameters: {'slug': slug, 'id': id},
        );
        return 'saved';
      }
      final status = switch (intent) {
        'archive' => 'ARCHIVED',
        'restore' => 'ACTIVE',
        _ => 'DISABLED',
      };
      await tx.execute(
        Sql.named('''
        UPDATE "Classroom" SET status = CAST(@status AS "ClassroomStatus"),
          "updatedAt" = now() WHERE id = @id
      '''),
        parameters: {'status': status, 'id': id},
      );
      return 'saved';
    });
  }

  Future<String> saveClassroomBoard(
    String userId,
    String classroomId,
    String layout,
  ) async {
    if (classroomId.length > 128 || layout.length > classroomMaxLayoutLength) {
      return 'invalid';
    }
    Object? decoded;
    try {
      decoded = jsonDecode(layout);
    } catch (_) {
      return 'invalid';
    }
    final normalized = normalizeClassroomLayout(decoded);
    if (normalized == null) return 'invalid';
    final changed = await rows(
      '''
      UPDATE "Classroom" c SET "homeLayout" = @layout, "updatedAt" = now()
      WHERE c.id = @classroomId AND EXISTS (
        SELECT 1 FROM "ClassroomMember" cm JOIN "SchoolMember" sm
          ON sm."schoolId" = c."schoolId" AND sm."userId" = cm."userId"
        JOIN "User" u ON u.id = cm."userId"
        WHERE cm."classroomId" = c.id AND cm."userId" = @userId
          AND cm.role IN ('OWNER', 'ADMIN', 'TEACHER')
          AND sm.role IN ('ADMIN', 'TEACHER') AND u."emailVerified" = true)
      RETURNING c.id
    ''',
      {
        'layout': jsonEncode(normalized),
        'classroomId': classroomId,
        'userId': userId,
      },
    );
    return changed.isEmpty ? 'forbidden' : 'saved';
  }

  Future<Map<String, dynamic>?> publicClassroom(String slug) async {
    final result = await rows(
      '''
      SELECT c.id, c.slug, c.name, c.description, c."welcomeText", c."homeLayout", c."schoolYear",
        c.grade, c."accentColor", cast(c.status AS text) AS status,
        s.name AS "schoolName"
      FROM "Classroom" c JOIN "School" s ON s.id = c."schoolId"
      WHERE c.slug = @slug LIMIT 1
    ''',
      {'slug': slug},
    );
    return result.firstOrNull;
  }

  Future<Map<String, dynamic>?> managedClassroom(
    String userId,
    String classroomId,
  ) async {
    final result = await rows(
      '''
      SELECT c.id, c.slug, c.name, c.description, c."welcomeText", c."homeLayout", c."schoolYear",
        c.grade, c."accentColor", cast(c.status AS text) AS status,
        cast(cm.role AS text) AS role, s.name AS "schoolName"
      FROM "Classroom" c JOIN "ClassroomMember" cm ON cm."classroomId" = c.id
      JOIN "School" s ON s.id = c."schoolId"
      WHERE c.id = @id AND cm."userId" = @userId
        AND EXISTS (SELECT 1 FROM "SchoolMember" school_member
          WHERE school_member."schoolId" = c."schoolId" AND school_member."userId" = @userId)
        AND (cm.role IN ('STUDENT', 'PARENT') OR EXISTS
          (SELECT 1 FROM "SchoolMember" sm JOIN "User" u ON u.id = sm."userId"
            WHERE sm."schoolId" = c."schoolId" AND sm."userId" = @userId
              AND sm.role IN ('ADMIN', 'TEACHER') AND u."emailVerified" = true))
      LIMIT 1
    ''',
      {'id': classroomId, 'userId': userId},
    );
    return result.firstOrNull;
  }

  Future<List<Map<String, dynamic>>> classroomContent(
    String classroomId,
    String kind,
  ) => rows(
    kind == 'announcements'
        ? '''
      SELECT id, title, body, visibility, "publishedAt" FROM "ClassroomAnnouncement"
      WHERE "classroomId" = @id ORDER BY "createdAt" DESC LIMIT 100
    '''
        : '''
      SELECT id, title, body, subject, visibility, "dueAt", "publishedAt"
      FROM "ClassroomAssignment" WHERE "classroomId" = @id
      ORDER BY "createdAt" DESC LIMIT 100
    ''',
    {'id': classroomId},
  );

  Future<String> createClassroomContent(
    String userId,
    Map<String, String> fields,
  ) async {
    final classroomId = fields['classroomId'] ?? '';
    final kind = fields['kind'] ?? '';
    final title = (fields['title'] ?? '').trim();
    final body = (fields['body'] ?? '').trim();
    final subject = (fields['subject'] ?? '').trim();
    final visibility = fields['visibility'] ?? 'PUBLIC';
    if (classroomId.length > 128 ||
        title.length < 3 ||
        title.length > 160 ||
        body.isEmpty ||
        body.length > 10000 ||
        !{'PUBLIC', 'MEMBERS', 'TEACHERS'}.contains(visibility) ||
        kind != 'announcement' && kind != 'assignment' ||
        kind == 'assignment' && (subject.length < 2 || subject.length > 80))
      return 'invalid';
    return pool.runTx((tx) async {
      final actor = await tx.execute(
        Sql.named('''
        SELECT 1 FROM "ClassroomMember" cm JOIN "Classroom" c ON c.id = cm."classroomId"
        WHERE cm."classroomId" = @classroomId AND cm."userId" = @userId
          AND cm.role IN ('OWNER', 'ADMIN', 'TEACHER') AND c.status = 'ACTIVE'
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
            AND sm."userId" = @userId AND sm.role IN ('ADMIN', 'TEACHER')) LIMIT 1
      '''),
        parameters: {'classroomId': classroomId, 'userId': userId},
      );
      if (actor.isEmpty) return 'forbidden';
      final id = _classroomUuid();
      if (kind == 'announcement') {
        await tx.execute(
          Sql.named('''
          INSERT INTO "ClassroomAnnouncement" (id, "classroomId", title, body, visibility,
            "publishedAt", "updatedAt")
          VALUES (@id, @classroomId, @title, @body, @visibility, now(), now())
        '''),
          parameters: {
            'id': id,
            'classroomId': classroomId,
            'title': title,
            'body': body,
            'visibility': visibility,
          },
        );
      } else {
        final due = DateTime.tryParse(fields['dueAt'] ?? '');
        if (fields['dueAt'] != null &&
            fields['dueAt']!.isNotEmpty &&
            due == null)
          return 'invalid';
        await tx.execute(
          Sql.named('''
          INSERT INTO "ClassroomAssignment" (id, "classroomId", title, body, subject,
            "dueAt", "allowLate", visibility, "publishedAt", "updatedAt")
          VALUES (@id, @classroomId, @title, @body, @subject, @dueAt,
            @allowLate, @visibility, now(), now())
        '''),
          parameters: {
            'id': id,
            'classroomId': classroomId,
            'title': title,
            'body': body,
            'subject': subject,
            'dueAt': due,
            'allowLate': fields['allowLate'] == 'on',
            'visibility': visibility,
          },
        );
      }
      return 'created';
    });
  }

  Future<String> addClassroomTeacher(
    String userId,
    Map<String, String> fields,
  ) async {
    final classroomId = fields['classroomId'] ?? '';
    final email = (fields['email'] ?? '').trim().toLowerCase();
    if (classroomId.length > 128 ||
        email.isEmpty ||
        email.length > 254 ||
        !email.contains('@')) {
      return 'invalid';
    }
    return pool.runTx((tx) async {
      final actor = await tx.execute(
        Sql.named('''
        SELECT c."schoolId" FROM "Classroom" c JOIN "ClassroomMember" cm
          ON cm."classroomId" = c.id
        WHERE c.id = @classroomId AND cm."userId" = @userId
          AND cm.role IN ('OWNER', 'ADMIN') AND c.status = 'ACTIVE'
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
            AND sm."userId" = @userId AND sm.role IN ('ADMIN', 'TEACHER')) LIMIT 1
      '''),
        parameters: {'classroomId': classroomId, 'userId': userId},
      );
      if (actor.isEmpty) return 'forbidden';
      final schoolId = actor.first.toColumnMap()['schoolId'];
      final teacher = await tx.execute(
        Sql.named('''
        SELECT u.id FROM "User" u JOIN "SchoolMember" sm ON sm."userId" = u.id
        WHERE lower(u.email) = @email AND sm."schoolId" = @schoolId
          AND sm.role IN ('TEACHER', 'ADMIN') AND u."emailVerified" = true LIMIT 1
      '''),
        parameters: {'email': email, 'schoolId': schoolId},
      );
      if (teacher.isEmpty) return 'teacherMissing';
      await tx.execute(
        Sql.named('''
        INSERT INTO "ClassroomMember" ("classroomId", "userId", role)
        VALUES (@classroomId, @teacherId, 'TEACHER')
        ON CONFLICT ("classroomId", "userId") DO NOTHING
      '''),
        parameters: {
          'classroomId': classroomId,
          'teacherId': teacher.first.toColumnMap()['id'],
        },
      );
      return 'saved';
    });
  }

  Future<String> addClassroomStudent(
    String userId,
    Map<String, String> fields,
  ) async {
    final classroomId = fields['classroomId'] ?? '';
    final email = (fields['email'] ?? '').trim().toLowerCase();
    if (classroomId.length > 128 ||
        email.isEmpty ||
        email.length > 254 ||
        !email.contains('@')) {
      return 'invalid';
    }
    return pool.runTx((tx) async {
      final actor = await tx.execute(
        Sql.named('''
        SELECT c."schoolId" FROM "Classroom" c JOIN "ClassroomMember" cm
          ON cm."classroomId" = c.id
        WHERE c.id = @classroomId AND cm."userId" = @userId
          AND cm.role IN ('OWNER', 'ADMIN') AND c.status = 'ACTIVE'
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
            AND sm."userId" = @userId AND sm.role IN ('ADMIN', 'TEACHER')) LIMIT 1
      '''),
        parameters: {'classroomId': classroomId, 'userId': userId},
      );
      if (actor.isEmpty) return 'forbidden';
      final student = await tx.execute(
        Sql.named('''
        SELECT u.id FROM "User" u JOIN "SchoolMember" sm ON sm."userId" = u.id
        WHERE lower(u.email) = @email AND sm."schoolId" = @schoolId
          AND u."emailVerified" = true LIMIT 1
      '''),
        parameters: {
          'email': email,
          'schoolId': actor.first.toColumnMap()['schoolId'],
        },
      );
      if (student.isEmpty) return 'studentMissing';
      await tx.execute(
        Sql.named('''
        INSERT INTO "ClassroomMember" ("classroomId", "userId", role)
        VALUES (@classroomId, @studentId, 'STUDENT')
        ON CONFLICT ("classroomId", "userId") DO NOTHING
      '''),
        parameters: {
          'classroomId': classroomId,
          'studentId': student.first.toColumnMap()['id'],
        },
      );
      return 'saved';
    });
  }

  Future<List<Map<String, dynamic>>> classroomStudents(
    String userId,
    String classroomId,
  ) => rows(
    '''
    SELECT u.name FROM "ClassroomMember" cm JOIN "User" u ON u.id = cm."userId"
    WHERE cm."classroomId" = @classroomId AND cm.role = 'STUDENT'
      AND EXISTS (SELECT 1 FROM "ClassroomMember" actor WHERE actor."classroomId" = cm."classroomId"
        AND actor."userId" = @userId AND actor.role IN ('OWNER', 'ADMIN', 'TEACHER'))
    ORDER BY u.name LIMIT 100
  ''',
    {'classroomId': classroomId, 'userId': userId},
  );

  Future<Map<String, dynamic>?> classroomAssignment(
    String classroomId,
    String assignmentId,
    String? userId,
  ) async {
    final result = await rows(
      '''
      SELECT a.id, a.title, a.body, a.subject, a."dueAt", a.visibility,
        c.slug, c.name AS "classroomName"
      FROM "ClassroomAssignment" a JOIN "Classroom" c ON c.id = a."classroomId"
      WHERE a.id = @assignmentId AND a."classroomId" = @classroomId AND c.status = 'ACTIVE'
        AND a."publishedAt" IS NOT NULL AND a."publishedAt" <= now()
        AND (a.visibility = 'PUBLIC' OR EXISTS
          (SELECT 1 FROM "ClassroomMember" cm WHERE cm."classroomId" = c.id AND cm."userId" = @userId
            AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
              AND sm."userId" = @userId)
            AND (a.visibility = 'MEMBERS' OR cm.role IN ('OWNER', 'ADMIN', 'TEACHER'))))
      LIMIT 1
    ''',
      {
        'classroomId': classroomId,
        'assignmentId': assignmentId,
        'userId': userId,
      },
    );
    return result.firstOrNull;
  }

  Future<Map<String, dynamic>?> ownClassroomSubmission(
    String userId,
    String classroomId,
    String assignmentId,
  ) async {
    final result = await rows(
      '''
      SELECT s.id, s.text, s.status, s.feedback, s."submittedAt", s."feedbackAt"
      FROM "ClassroomSubmission" s WHERE s."classroomId" = @classroomId
        AND s."assignmentId" = @assignmentId AND s."userId" = @userId LIMIT 1
    ''',
      {
        'classroomId': classroomId,
        'assignmentId': assignmentId,
        'userId': userId,
      },
    );
    return result.firstOrNull;
  }

  Future<String> submitClassroomText(
    String userId,
    String classroomId,
    String assignmentId,
    String text,
  ) async {
    final answer = text.trim();
    if (answer.isEmpty || answer.length > 12000 || assignmentId.length > 128)
      return 'invalid';
    return pool.runTx((tx) async {
      final assignment = await tx.execute(
        Sql.named('''
        SELECT a."dueAt", a."allowLate" FROM "ClassroomAssignment" a
        JOIN "Classroom" c ON c.id = a."classroomId"
        JOIN "ClassroomMember" cm ON cm."classroomId" = c.id
        WHERE a.id = @assignmentId AND c.id = @classroomId
          AND c.status = 'ACTIVE' AND cm."userId" = @userId AND cm.role = 'STUDENT'
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
            AND sm."userId" = @userId)
          AND a."publishedAt" IS NOT NULL AND a."publishedAt" <= now()
          AND a.visibility IN ('PUBLIC', 'MEMBERS') LIMIT 1
      '''),
        parameters: {
          'assignmentId': assignmentId,
          'classroomId': classroomId,
          'userId': userId,
        },
      );
      if (assignment.isEmpty) return 'forbidden';
      final due = assignment.first.toColumnMap()['dueAt'] as DateTime?;
      final late = due != null && DateTime.now().isAfter(due);
      if (late && assignment.first.toColumnMap()['allowLate'] != true)
        return 'closed';
      await tx.execute(
        Sql.named('''
        INSERT INTO "ClassroomSubmission" (id, "classroomId", "assignmentId",
          "userId", text, status, "updatedAt")
        VALUES (@id, @classroomId, @assignmentId, @userId, @text, @status, now())
        ON CONFLICT ("assignmentId", "userId") DO UPDATE SET
          text = EXCLUDED.text, status = EXCLUDED.status, "submittedAt" = now(),
          "updatedAt" = now(), feedback = NULL, "feedbackAt" = NULL
      '''),
        parameters: {
          'id': _classroomUuid(),
          'classroomId': classroomId,
          'assignmentId': assignmentId,
          'userId': userId,
          'text': answer,
          'status': late ? 'LATE' : 'SUBMITTED',
        },
      );
      return late ? 'late' : 'submitted';
    });
  }

  Future<String> submitClassroomFile(
    String userId,
    String classroomId,
    String assignmentId,
    String answer,
    String filename,
    String mime,
    List<int> content,
  ) async {
    if (assignmentId.length > 128 ||
        answer.length > 12000 ||
        content.isEmpty ||
        content.length > 10 * 1024 * 1024)
      return 'invalid';
    return pool.runTx((tx) async {
      final assignment = await tx.execute(
        Sql.named('''
        SELECT a."dueAt", a."allowLate" FROM "ClassroomAssignment" a
        JOIN "Classroom" c ON c.id = a."classroomId"
        JOIN "ClassroomMember" cm ON cm."classroomId" = c.id
        WHERE a.id = @assignmentId AND c.id = @classroomId
          AND c.status = 'ACTIVE' AND cm."userId" = @userId AND cm.role = 'STUDENT'
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
            AND sm."userId" = @userId)
          AND a."publishedAt" IS NOT NULL AND a."publishedAt" <= now()
          AND a.visibility IN ('PUBLIC', 'MEMBERS') LIMIT 1
      '''),
        parameters: {
          'assignmentId': assignmentId,
          'classroomId': classroomId,
          'userId': userId,
        },
      );
      if (assignment.isEmpty) return 'forbidden';
      final due = assignment.first.toColumnMap()['dueAt'] as DateTime?;
      final late = due != null && DateTime.now().isAfter(due);
      if (late && assignment.first.toColumnMap()['allowLate'] != true)
        return 'closed';
      final existing = await tx.execute(
        Sql.named('''
        SELECT id FROM "ClassroomSubmission" WHERE "assignmentId" = @assignmentId
          AND "userId" = @userId FOR UPDATE
      '''),
        parameters: {'assignmentId': assignmentId, 'userId': userId},
      );
      final submissionId = existing.isEmpty
          ? _classroomUuid()
          : existing.first.toColumnMap()['id'] as String;
      if (existing.isEmpty) {
        await tx.execute(
          Sql.named('''
          INSERT INTO "ClassroomSubmission" (id, "classroomId", "assignmentId",
            "userId", text, status, "updatedAt")
          VALUES (@id, @classroomId, @assignmentId, @userId, @text, @status, now())
        '''),
          parameters: {
            'id': submissionId,
            'classroomId': classroomId,
            'assignmentId': assignmentId,
            'userId': userId,
            'text': answer.trim(),
            'status': late ? 'LATE' : 'SUBMITTED',
          },
        );
      } else {
        final count = await tx.execute(
          Sql.named('''
          SELECT count(*)::int AS count FROM "ClassroomSubmissionFile"
          WHERE "submissionId" = @submissionId
        '''),
          parameters: {'submissionId': submissionId},
        );
        if ((count.first.toColumnMap()['count'] as int) >= 3) return 'limit';
        await tx.execute(
          Sql.named('''
          UPDATE "ClassroomSubmission" SET text = CASE WHEN @text = '' THEN text ELSE @text END,
            status = @status, "submittedAt" = now(), "updatedAt" = now(),
            feedback = NULL, "feedbackAt" = NULL WHERE id = @submissionId
        '''),
          parameters: {
            'text': answer.trim(),
            'status': late ? 'LATE' : 'SUBMITTED',
            'submissionId': submissionId,
          },
        );
      }
      await tx.execute(
        Sql.named('''
        INSERT INTO "ClassroomSubmissionFile" (id, "classroomId", "submissionId",
          filename, "mimeType", size, content)
        VALUES (@id, @classroomId, @submissionId, @filename, @mime, @size, @content)
      '''),
        parameters: {
          'id': _classroomUuid(),
          'classroomId': classroomId,
          'submissionId': submissionId,
          'filename': filename,
          'mime': mime,
          'size': content.length,
          'content': content,
        },
      );
      return late ? 'late' : 'submitted';
    });
  }

  Future<List<Map<String, dynamic>>> classroomSubmissionFiles(
    String submissionId,
  ) => rows(
    '''
    SELECT id, filename, size FROM "ClassroomSubmissionFile"
    WHERE "submissionId" = @submissionId ORDER BY "createdAt", id
  ''',
    {'submissionId': submissionId},
  );

  Future<Map<String, dynamic>?> classroomFile(
    String userId,
    String fileId, {
    String classroomId = '',
  }) async {
    final found = await rows(
      '''
      SELECT f.filename, f."mimeType", f.content FROM "ClassroomSubmissionFile" f
      JOIN "ClassroomSubmission" s ON s.id = f."submissionId"
      JOIN "Classroom" c ON c.id = s."classroomId"
      JOIN "ClassroomMember" cm ON cm."classroomId" = c.id AND cm."userId" = @userId
      JOIN "SchoolMember" sm ON sm."schoolId" = c."schoolId" AND sm."userId" = @userId
      WHERE f.id = @fileId AND (@classroomId = '' OR c.id = @classroomId)
        AND (s."userId" = @userId OR
        (cm.role IN ('OWNER', 'ADMIN', 'TEACHER') AND sm.role IN ('ADMIN', 'TEACHER')))
      LIMIT 1
    ''',
      {'userId': userId, 'fileId': fileId, 'classroomId': classroomId},
    );
    return found.firstOrNull;
  }

  Future<List<Map<String, dynamic>>> classroomSubmissionsForTeacher(
    String userId,
    String classroomId,
    String assignmentId,
  ) => rows(
    '''
    SELECT s.id, s.text, s.status, s.feedback, s."submittedAt", u.name AS "studentName"
    FROM "ClassroomSubmission" s JOIN "User" u ON u.id = s."userId"
    WHERE s."classroomId" = @classroomId AND s."assignmentId" = @assignmentId
      AND EXISTS (SELECT 1 FROM "ClassroomMember" cm WHERE cm."classroomId" = s."classroomId"
        AND cm."userId" = @userId AND cm.role IN ('OWNER', 'ADMIN', 'TEACHER')
        AND EXISTS (SELECT 1 FROM "SchoolMember" sm JOIN "Classroom" c ON c."schoolId" = sm."schoolId"
          WHERE c.id = s."classroomId" AND sm."userId" = @userId
            AND sm.role IN ('ADMIN', 'TEACHER')))
    ORDER BY s."submittedAt" DESC LIMIT 100
  ''',
    {
      'userId': userId,
      'classroomId': classroomId,
      'assignmentId': assignmentId,
    },
  );

  Future<String> giveClassroomFeedback(
    String userId,
    String classroomId,
    String submissionId,
    String feedback,
  ) async {
    final note = feedback.trim();
    if (note.isEmpty || note.length > 5000) return 'invalid';
    final updated = await rows(
      '''
      UPDATE "ClassroomSubmission" s SET feedback = @feedback,
        "feedbackAt" = now(), status = 'REVIEWED', "updatedAt" = now()
      WHERE s.id = @submissionId AND s."classroomId" = @classroomId
        AND EXISTS (SELECT 1 FROM "ClassroomMember" cm WHERE cm."classroomId" = s."classroomId"
          AND cm."userId" = @userId AND cm.role IN ('OWNER', 'ADMIN', 'TEACHER')
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm JOIN "Classroom" c ON c."schoolId" = sm."schoolId"
            WHERE c.id = s."classroomId" AND sm."userId" = @userId
              AND sm.role IN ('ADMIN', 'TEACHER')))
      RETURNING s.id
    ''',
      {
        'feedback': note,
        'submissionId': submissionId,
        'classroomId': classroomId,
        'userId': userId,
      },
    );
    return updated.isEmpty ? 'forbidden' : 'saved';
  }

  Future<List<Map<String, dynamic>>> classroomTeachers(
    String userId,
    String classroomId,
  ) => rows(
    '''
    SELECT u.name, cast(cm.role AS text) AS role FROM "ClassroomMember" cm
    JOIN "User" u ON u.id = cm."userId"
    WHERE cm."classroomId" = @classroomId AND cm.role IN ('OWNER', 'ADMIN', 'TEACHER')
      AND EXISTS (SELECT 1 FROM "ClassroomMember" actor WHERE actor."classroomId" = cm."classroomId"
        AND actor."userId" = @userId AND actor.role IN ('OWNER', 'ADMIN', 'TEACHER'))
    ORDER BY cm."createdAt"
  ''',
    {'classroomId': classroomId, 'userId': userId},
  );

  Future<List<Map<String, dynamic>>> publicClassroomAnnouncements(
    String classroomId,
  ) => rows(
    '''
    SELECT id, title, body, "publishedAt" FROM "ClassroomAnnouncement"
    WHERE "classroomId" = @id AND visibility = 'PUBLIC'
      AND "publishedAt" IS NOT NULL AND "publishedAt" <= now()
    ORDER BY "publishedAt" DESC, id DESC LIMIT 50
  ''',
    {'id': classroomId},
  );

  Future<List<Map<String, dynamic>>> visibleClassroomAnnouncements(
    String classroomId,
    String? userId,
  ) => rows(
    '''
    SELECT a.id, a.title, a.body, a."publishedAt" FROM "ClassroomAnnouncement" a
    JOIN "Classroom" c ON c.id = a."classroomId"
    WHERE a."classroomId" = @id AND a."publishedAt" IS NOT NULL AND a."publishedAt" <= now()
      AND (a.visibility = 'PUBLIC' OR EXISTS
        (SELECT 1 FROM "ClassroomMember" cm WHERE cm."classroomId" = a."classroomId"
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
            AND sm."userId" = @userId)
          AND cm."userId" = @userId AND (a.visibility = 'MEMBERS' OR
            cm.role IN ('OWNER', 'ADMIN', 'TEACHER'))))
    ORDER BY a."publishedAt" DESC, a.id DESC LIMIT 50
  ''',
    {'id': classroomId, 'userId': userId},
  );

  Future<List<Map<String, dynamic>>> publicClassroomAssignments(
    String classroomId,
  ) => rows(
    '''
    SELECT id, title, body, subject, "dueAt", "publishedAt" FROM "ClassroomAssignment"
    WHERE "classroomId" = @id AND visibility = 'PUBLIC'
      AND "publishedAt" IS NOT NULL AND "publishedAt" <= now()
    ORDER BY "publishedAt" DESC, id DESC LIMIT 50
  ''',
    {'id': classroomId},
  );

  Future<List<Map<String, dynamic>>> visibleClassroomAssignments(
    String classroomId,
    String? userId,
  ) => rows(
    '''
    SELECT a.id, a.title, a.body, a.subject, a."dueAt", a."publishedAt"
    FROM "ClassroomAssignment" a
    JOIN "Classroom" c ON c.id = a."classroomId"
    WHERE a."classroomId" = @id AND a."publishedAt" IS NOT NULL AND a."publishedAt" <= now()
      AND (a.visibility = 'PUBLIC' OR EXISTS
        (SELECT 1 FROM "ClassroomMember" cm WHERE cm."classroomId" = a."classroomId"
          AND EXISTS (SELECT 1 FROM "SchoolMember" sm WHERE sm."schoolId" = c."schoolId"
            AND sm."userId" = @userId)
          AND cm."userId" = @userId AND (a.visibility = 'MEMBERS' OR
            cm.role IN ('OWNER', 'ADMIN', 'TEACHER'))))
    ORDER BY a."publishedAt" DESC, a.id DESC LIMIT 50
  ''',
    {'id': classroomId, 'userId': userId},
  );
}

String classroomDashboardPage(
  List<Map<String, dynamic>> schools,
  List<Map<String, dynamic>> classrooms,
  String? result,
) {
  final cards = classrooms
      .map(
        (classroom) =>
            '''<article class="card stack">
    <h2>${escape(classroom['name'] as String)}</h2>
    <p>${escape(classroom['schoolName'] as String)} · ${escape(classroom['role'] as String)}</p>
    <a href="${classroomUrl(classroom['slug'] as String)}">${escape(classroomUrl(classroom['slug'] as String))}</a>
    <a href="/dashboard/classrooms/${escape(classroom['id'] as String)}">Verwalten</a>
  </article>''',
      )
      .join();
  final options = schools
      .map(
        (school) =>
            '<option value="${escape(school['id'] as String)}">${escape(school['name'] as String)}</option>',
      )
      .join();
  return '''<div class="stack"><h1>Meine Klassenhomepages</h1>
    ${result == null ? '' : '<p role="status">${result == 'taken'
            ? 'Dieser Spitzname ist bereits vergeben.'
            : result == 'forbidden'
            ? 'Für diese Schule fehlt die Lehrkraftberechtigung.'
            : 'Bitte Eingaben prüfen.'}</p>'}
    ${classrooms.isEmpty ? '<p>Du verwaltest noch keine Klassenhomepage.</p>' : '<div class="grid">$cards</div>'}
    ${schools.isEmpty ? '<p>Eine freigegebene Lehrkraftrolle in einer Schule ist zum Erstellen erforderlich.</p>' : '''
    <form method="post" action="/dashboard/classrooms/create" class="card stack">
      <h2>Klassenhomepage erstellen</h2>
      <label>Schule<select name="schoolId" required>$options</select></label>
      <label>Klassenname<input name="name" minlength="3" maxlength="100" required></label>
      <label>Spitzname<input id="classroom-slug" name="slug" minlength="2" maxlength="63" pattern="[a-z0-9]([a-z0-9-]*[a-z0-9])" required></label>
      <p id="classroom-slug-preview" role="status">Adresse: https://[spitzname].klassen.benconnect.cyou</p>
      <p id="classroom-slug-suggestions"></p>
      <label>Schuljahr<input name="schoolYear" maxlength="30"></label>
      <label>Klassenstufe<input name="grade" maxlength="30"></label>
      <label>Beschreibung<textarea name="description" maxlength="1000"></textarea></label>
      <label>Begrüßung<textarea name="welcomeText" maxlength="1000"></textarea></label>
      <label>Akzentfarbe<input name="accentColor" type="color" value="#2563eb"></label>
      <button>Klassenhomepage erstellen</button>
    </form>'''}
    <script>
      (() => {
        const input = document.getElementById('classroom-slug');
        const preview = document.getElementById('classroom-slug-preview');
        const suggestions = document.getElementById('classroom-slug-suggestions');
        if (!input || !preview || !suggestions) return;
        let sequence = 0;
        input.addEventListener('input', async () => {
          const current = ++sequence;
          const slug = input.value;
          preview.textContent = 'Adresse: https://' + (slug || '[spitzname]') + '.klassen.benconnect.cyou';
          suggestions.textContent = '';
          if (!slug) return;
          try {
            const response = await fetch('/api/classrooms/check-slug?slug=' + encodeURIComponent(slug));
            const data = await response.json();
            if (current !== sequence) return;
            preview.textContent += data.valid ? (data.available ? ' · verfügbar' : ' · bereits vergeben') : ' · ungültig oder reserviert';
            if (data.suggestions && data.suggestions.length) {
              suggestions.textContent = 'Vorschläge: ' + data.suggestions.join(', ');
            }
          } catch (_) { preview.textContent += ' · Verfügbarkeit nicht prüfbar'; }
        });
      })();
    </script>
  </div>''';
}

String classroomManagePage(
  Map<String, dynamic> classroom,
  List<Map<String, dynamic>> announcements,
  List<Map<String, dynamic>> assignments,
  List<Map<String, dynamic>> teachers,
  List<Map<String, dynamic>> students,
  String? result,
) {
  final id = escape(classroom['id'] as String);
  final canInvite = {'OWNER', 'ADMIN'}.contains(classroom['role']);
  return '''<div class="stack"><h1>${escape(classroom['name'] as String)} verwalten</h1>
    <p><a href="/dashboard/classrooms">Meine Klassen</a> · <a href="${classroomUrl(classroom['slug'] as String)}">Öffentliche Homepage</a></p>
    ${result == null ? '' : '<p role="status">${result == 'created' || result == 'saved'
            ? 'Gespeichert.'
            : result == 'teacherMissing'
            ? 'Die Lehrkraft ist in dieser Schule nicht freigeschaltet.'
            : 'Änderung nicht möglich.'}</p>'}
    <section class="card stack"><h2>Homepage gestalten</h2>
      <p>Wähle eine Vorlage, ordne die Karten und ergänze Textkarten, Links oder API-Schnittstellen.</p>
      <form method="post" action="/dashboard/classrooms/board" id="classroom-board-editor" data-layout="${escape(jsonEncode(parseStoredClassroomLayout(classroom['homeLayout'] as String)))}">
        <input type="hidden" name="classroomId" value="$id"><input type="hidden" name="layout" id="classroom-board-layout">
        <fieldset class="template-picker"><legend>Vorlage</legend>
          <label class="template-option"><input type="radio" name="template" value="pinnwand"> <strong>Pinnwand</strong><span>Karten in Spalten, wie auf einer Pinnwand</span></label>
          <label class="template-option"><input type="radio" name="template" value="raster"> <strong>Raster</strong><span>Gleich große Kacheln in einem Raster</span></label>
          <label class="template-option"><input type="radio" name="template" value="liste"> <strong>Liste</strong><span>Karten untereinander, gut lesbar auf dem Handy</span></label>
        </fieldset>
        <div id="classroom-board-cards" class="board-grid" data-template="pinnwand"></div>
        <div class="cluster board-add-row">
          <button type="button" class="board-add" data-type="note">+ Textkarte</button>
          <button type="button" class="board-add" data-type="link">+ Linkkarte</button>
          <button type="button" class="board-add" data-type="api">+ API-Schnittstelle</button>
        </div>
        <p class="hint">Links und API-Adressen müssen mit https:// beginnen.</p>
        <button type="submit">Homepage speichern</button>
      </form><script src="/classroom-board.js" defer></script>
    </section>
    <section class="card stack"><h2>Nachrichten</h2>
      ${announcements.map((item) => '<p>${escape(item['title'] as String)} · ${escape(item['visibility'] as String)}</p>').join()}
      <form method="post" action="/dashboard/classrooms/content" class="stack">
        <input type="hidden" name="classroomId" value="$id"><input type="hidden" name="kind" value="announcement">
        <label>Titel<input name="title" minlength="3" maxlength="160" required></label>
        <label>Text<textarea name="body" maxlength="10000" required></textarea></label>
        <label>Sichtbarkeit<select name="visibility"><option value="PUBLIC">Öffentlich</option><option value="MEMBERS">Klassenmitglieder</option><option value="TEACHERS">Lehrkräfte</option></select></label>
        <button>Nachricht veröffentlichen</button>
      </form>
    </section>
    <section class="card stack"><h2>Hausaufgaben</h2>
      ${assignments.map((item) => '<p><a href="/dashboard/classrooms/$id/assignments/${escape(item['id'] as String)}">${escape(item['title'] as String)}</a> · ${escape(item['subject'] as String)} · ${escape(item['visibility'] as String)}</p>').join()}
      <form method="post" action="/dashboard/classrooms/content" class="stack">
        <input type="hidden" name="classroomId" value="$id"><input type="hidden" name="kind" value="assignment">
        <label>Titel<input name="title" minlength="3" maxlength="160" required></label>
        <label>Aufgabe<textarea name="body" maxlength="10000" required></textarea></label>
        <label>Fach<input name="subject" minlength="2" maxlength="80" required></label>
        <label>Abgabe bis (UTC)<input name="dueAt" type="datetime-local"></label>
        <label><input name="allowLate" type="checkbox"> Verspätete Abgabe erlauben</label>
        <label>Sichtbarkeit<select name="visibility"><option value="PUBLIC">Öffentlich</option><option value="MEMBERS">Klassenmitglieder</option><option value="TEACHERS">Lehrkräfte</option></select></label>
        <button>Hausaufgabe veröffentlichen</button>
      </form>
    </section>
    <section class="card stack"><h2>Lehrkräfte</h2>
      ${teachers.map((teacher) => '<p>${escape(teacher['name'] as String)} · ${escape(teacher['role'] as String)}</p>').join()}
      ${canInvite ? '''<form method="post" action="/dashboard/classrooms/teacher" class="stack">
        <input type="hidden" name="classroomId" value="$id">
        <label>Freigeschaltete Lehrkraft per E-Mail hinzufügen<input name="email" type="email" maxlength="254" required></label>
        <button>Lehrkraft hinzufügen</button>
      </form>''' : ''}
    </section>
    <section class="card stack"><h2>Schülerinnen und Schüler</h2>
      ${students.map((student) => '<p>${escape(student['name'] as String)}</p>').join()}
      ${canInvite ? '''<form method="post" action="/dashboard/classrooms/student" class="stack">
        <input type="hidden" name="classroomId" value="$id">
        <label>Schulmitglied per E-Mail hinzufügen<input name="email" type="email" maxlength="254" required></label>
        <button>Schülerkonto hinzufügen</button>
      </form>''' : ''}
    </section>
    ${classroom['role'] == 'OWNER' ? '''<section class="card stack"><h2>Einstellungen</h2>
      <form method="post" action="/dashboard/classrooms/settings" class="stack">
        <input type="hidden" name="classroomId" value="$id"><input type="hidden" name="intent" value="rename">
        <label>Neuer Spitzname<input name="slug" value="${escape(classroom['slug'] as String)}" minlength="2" maxlength="63" pattern="[a-z0-9]([a-z0-9-]*[a-z0-9])" required></label>
        <button>Adresse ändern</button>
      </form>
      <form method="post" action="/dashboard/classrooms/settings">
        <input type="hidden" name="classroomId" value="$id">
        <button name="intent" value="${classroom['status'] == 'ACTIVE' ? 'archive' : 'restore'}">${classroom['status'] == 'ACTIVE' ? 'Klasse archivieren' : 'Klasse wieder aktivieren'}</button>
      </form>
    </section>''' : ''}
  </div>''';
}

String classroomPublicPage(
  Map<String, dynamic> classroom,
  String path,
  List<Map<String, dynamic>> announcements,
  List<Map<String, dynamic>> assignments,
) {
  final name = escape(classroom['name'] as String);
  final school = escape(classroom['schoolName'] as String);
  final status = classroom['status'] as String;
  final color = escape(classroom['accentColor'] as String);
  final layout = parseStoredClassroomLayout(classroom['homeLayout'] as String);
  final template = escape(layout['template'] as String);
  final cards = (layout['cards'] as List<dynamic>)
      .whereType<Map<String, dynamic>>()
      .where((card) => card['visible'] == true);
  final board = cards
      .map(
        (card) => switch (card['type']) {
          'link' =>
            '<article class="card stack"><h2><a href="${escape(card['url'] as String)}" target="_blank" rel="noopener noreferrer nofollow">${escape(card['title'] as String)}</a></h2>${(card['body'] as String).isEmpty ? '' : '<p>${escape(card['body'] as String)}</p>'}<p class="card-url">${escape(card['url'] as String)}</p></article>',
          'api' =>
            '<article class="card stack api-card"><p class="api-method">${escape(card['method'] as String)}</p><h2>${escape(card['title'] as String)}</h2>${(card['body'] as String).isEmpty ? '' : '<p>${escape(card['body'] as String)}</p>'}<code class="api-endpoint">${escape(card['method'] as String)} ${escape(card['url'] as String)}</code><p><a href="${escape(card['url'] as String)}" target="_blank" rel="noopener noreferrer nofollow">Schnittstelle öffnen</a></p></article>',
          'welcome' =>
            '<article class="card stack"><h2>Willkommen</h2><p>${escape(classroom['welcomeText'] as String)}</p><p>${escape(classroom['description'] as String)}</p></article>',
          'announcements' =>
            '<article class="card stack"><h2>Nachrichten</h2>${announcements.isEmpty ? '<p>Keine Nachrichten.</p>' : announcements.take(3).map((item) => '<p><strong>${escape(item['title'] as String)}</strong><br>${escape(item['body'] as String)}</p>').join()}<p><a href="/nachrichten">Alle Nachrichten</a></p></article>',
          'assignments' =>
            '<article class="card stack"><h2>Hausaufgaben</h2>${assignments.isEmpty ? '<p>Keine Hausaufgaben.</p>' : assignments.take(3).map((item) => '<p><a href="/hausaufgaben/${escape(item['id'] as String)}">${escape(item['title'] as String)}</a></p>').join()}<p><a href="/hausaufgaben">Alle Hausaufgaben</a></p></article>',
          'note' =>
            '<article class="card stack"><h2>${escape(card['title'] as String)}</h2><p>${escape(card['body'] as String)}</p></article>',
          _ => '',
        },
      )
      .join();
  final body = status == 'ACTIVE'
      ? switch (path) {
          '/' =>
            '''<section class="classroom-hero"><p class="classroom-kicker">$school</p><h1>$name</h1></section><div class="classroom-board board-grid" data-template="$template">$board</div>''',
          '/nachrichten' =>
            '<h1>Nachrichten</h1>${announcements.isEmpty ? '<p>Keine veröffentlichten Nachrichten.</p>' : announcements.map((item) => '<article class="card stack"><h2>${escape(item['title'] as String)}</h2><p>${escape(item['body'] as String)}</p></article>').join()}',
          '/hausaufgaben' =>
            '<h1>Hausaufgaben</h1>${assignments.isEmpty ? '<p>Keine veröffentlichten Hausaufgaben.</p>' : assignments.map((item) => '<article class="card stack"><h2><a href="/hausaufgaben/${escape(item['id'] as String)}">${escape(item['title'] as String)}</a></h2><p>${escape(item['body'] as String)}</p><p>Fach: ${escape(item['subject'] as String)}</p></article>').join()}',
          _ => '<h1>Seite nicht gefunden</h1>',
        }
      : '<h1>${status == 'ARCHIVED' ? 'Klasse archiviert' : 'Klasse nicht verfügbar'}</h1>';
  final title = path == '/nachrichten'
      ? 'Nachrichten'
      : path == '/hausaufgaben'
      ? 'Hausaufgaben'
      : name;
  return '''<!doctype html><html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
    <title>$title · $name · BenConnect Klassen</title><link rel="stylesheet" href="/style.css"><style>
      :root{--accent:$color}
      .classroom-page{background:#f2f4f8}
      .classroom-page .bar{background:#fff;border-bottom:0;box-shadow:0 1px 0 rgba(15,23,42,.06),0 2px 12px rgba(15,23,42,.04);position:sticky;top:0;z-index:10}
      .classroom-page .brand{color:var(--accent);font-weight:800;font-size:1.1rem;letter-spacing:-.02em}
      .classroom-page .main-nav{gap:.25rem}
      .classroom-page .main-nav a{padding:.42rem .9rem;border-radius:999px;color:#334155;font-weight:600;text-decoration:none;font-size:.95rem}
      .classroom-page .main-nav a:hover{background:#eef2f7;color:#0f172a}
      .classroom-page main{padding-block:1.5rem 3rem;gap:1.5rem}
      .classroom-hero{position:relative;overflow:hidden;color:#fff;border-radius:1.5rem;padding:clamp(2rem,6vw,3.5rem) clamp(1.5rem,5vw,3.25rem);background:linear-gradient(135deg,var(--accent) 0%,color-mix(in srgb,var(--accent) 55%,#0f172a) 100%);box-shadow:0 18px 40px -12px color-mix(in srgb,var(--accent) 60%,transparent)}
      .classroom-hero::after{content:"";position:absolute;right:-60px;top:-60px;width:260px;height:260px;border-radius:50%;background:rgba(255,255,255,.12);pointer-events:none}
      .classroom-hero h1{font-size:clamp(2.1rem,5.5vw,3.4rem);font-weight:850;letter-spacing:-.035em;line-height:1.05;margin-top:.5rem}
      .classroom-kicker{display:inline-block;padding:.3rem .8rem;border-radius:999px;background:rgba(255,255,255,.18);font-size:.85rem;font-weight:650;letter-spacing:.02em}
      .classroom-page h1{font-weight:800;letter-spacing:-.03em;color:#0f172a}
      .classroom-board .card,.classroom-page article.card{position:relative;height:auto;overflow-wrap:anywhere;white-space:pre-wrap;border:0;border-radius:1rem;background:#fff;padding:1.25rem 1.35rem 1.4rem;box-shadow:0 1px 2px rgba(15,23,42,.06),0 8px 24px -8px rgba(15,23,42,.12);transition:transform .18s ease,box-shadow .18s ease}
      .classroom-board .card::before,.classroom-page article.card::before{content:"";position:absolute;left:1.35rem;right:1.35rem;top:0;height:4px;border-radius:0 0 4px 4px;background:var(--accent)}
      .classroom-board .card:hover,.classroom-page article.card:hover{transform:translateY(-3px);box-shadow:0 2px 4px rgba(15,23,42,.06),0 16px 32px -10px rgba(15,23,42,.18)}
      .classroom-board .card h2,.classroom-page article.card h2{font-size:1.15rem;font-weight:750;letter-spacing:-.015em;color:#0f172a;margin-top:.35rem}
      .classroom-board .card p,.classroom-page article.card p{color:#334155}
      .classroom-page a{color:var(--accent);font-weight:600}
      .classroom-page p:empty{display:none}
      .classroom-page .card-url{font-size:.85rem;color:#64748b;overflow-wrap:anywhere;white-space:normal}
      .classroom-page .api-method{display:inline-block;align-self:flex-start;padding:.2rem .6rem;border-radius:.5rem;background:color-mix(in srgb,var(--accent) 12%,#fff);color:var(--accent);font-size:.78rem;font-weight:800;letter-spacing:.04em}
      .classroom-page .api-endpoint{display:block;padding:.6rem .75rem;border-radius:.6rem;background:#0f172a;color:#e2e8f0;font-size:.85rem;white-space:pre-wrap;overflow-wrap:anywhere}
      @media (max-width:640px){.classroom-hero{border-radius:1rem}.classroom-board{gap:1rem}}
    </style></head>
    <body class="classroom-page"><a class="skip" href="#main">Zum Inhalt</a><header class="bar"><div class="wrap cluster">
      <a class="brand" href="/">$name</a><nav class="main-nav" aria-label="Klassen-Navigation"><a href="/">Startseite</a><a href="/nachrichten">Nachrichten</a><a href="/hausaufgaben">Hausaufgaben</a><a href="/dashboard">Klassenbereich</a></nav>
    </div></header><main class="wrap stack" id="main">$body</main><footer><div class="wrap">$school · <a href="https://benconnect.cyou">BenConnect</a></div></footer></body></html>''';
}

String classroomAssignmentPage(
  Map<String, dynamic> assignment,
  Map<String, dynamic>? membership,
  Map<String, dynamic>? submission,
  String? result,
  List<Map<String, dynamic>> files,
) {
  final title = escape(assignment['title'] as String);
  final id = escape(assignment['id'] as String);
  final canSubmit = membership?['role'] == 'STUDENT';
  return '''<!doctype html><html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
    <title>$title · BenConnect Klassen</title><link rel="stylesheet" href="/style.css"></head>
    <body><main class="wrap stack"><p><a href="/hausaufgaben">Hausaufgaben</a></p>
      <h1>$title</h1><p>Fach: ${escape(assignment['subject'] as String)}</p>
      <p>${escape(assignment['body'] as String)}</p>
      ${result == null ? '' : '<p role="status">${result == 'late'
            ? 'Verspätet abgegeben.'
            : result == 'submitted'
            ? 'Abgabe gespeichert.'
            : 'Abgabe nicht möglich.'}</p>'}
      ${canSubmit
      ? '''<section class="card stack"><h2>Deine Abgabe</h2>
        ${submission == null ? '' : '<p>Status: ${escape(submission['status'] as String)}</p>'}
        ${submission?['feedback'] == null ? '' : '<p>Rückmeldung: ${escape(submission!['feedback'] as String)}</p>'}
        ${files.isEmpty ? '' : '<h3>Deine Dateien</h3><ul>${files.map((file) => '<li><a href="/dateien/${escape(file['id'] as String)}">${escape(file['filename'] as String)}</a></li>').join()}</ul>'}
        <form method="post" action="/abgabe" class="stack"><input type="hidden" name="assignmentId" value="$id">
          <label>Antwort<textarea name="text" maxlength="12000" required>${submission == null ? '' : escape(submission['text'] as String)}</textarea></label>
          <button>Antwort abgeben</button>
        </form>
        <form method="post" action="/abgabe" enctype="multipart/form-data" class="stack">
          <input type="hidden" name="assignmentId" value="$id">
          <label>Datei hochladen (PDF, PNG, JPG oder TXT; maximal 10 MB)
            <input type="file" name="file" accept=".pdf,.png,.jpg,.jpeg,.txt" required></label>
          <button>Datei abgeben</button>
          <p>Bis zu drei Dateien pro Hausaufgabe. Deine Lehrkräfte können die Dateien sehen.</p>
        </form></section>'''
      : membership == null
      ? '''<p><a href="/login?next=${Uri.encodeComponent('/hausaufgaben/${assignment['id']}')}">Anmelden, um abzugeben</a></p>'''
      : ''}
    </main></body></html>''';
}

String classroomSubmissionsPage(
  Map<String, dynamic> classroom,
  Map<String, dynamic> assignment,
  List<Map<String, dynamic>> submissions,
  String? result,
  Map<String, List<Map<String, dynamic>>> files,
) {
  final classroomId = escape(classroom['id'] as String);
  final assignmentId = escape(assignment['id'] as String);
  return '''<div class="stack"><p><a href="/dashboard/classrooms/$classroomId">Zur Klassenverwaltung</a></p>
    <h1>Abgaben: ${escape(assignment['title'] as String)}</h1>
    ${result == null ? '' : '<p role="status">${result == 'saved' ? 'Rückmeldung gespeichert.' : 'Rückmeldung nicht möglich.'}</p>'}
    ${submissions.isEmpty ? '<p>Noch keine Abgaben.</p>' : submissions.map((submission) => '''<article class="card stack">
      <h2>${escape(submission['studentName'] as String)}</h2>
      <p>Status: ${escape(submission['status'] as String)}</p><p>${escape(submission['text'] as String)}</p>
      ${(files[submission['id']] ?? []).isEmpty ? '' : '<ul>${(files[submission['id']] ?? []).map((file) => '<li><a href="/dashboard/classroom-files/${escape(file['id'] as String)}">${escape(file['filename'] as String)}</a></li>').join()}</ul>'}
      ${submission['feedback'] == null ? '' : '<p>Rückmeldung: ${escape(submission['feedback'] as String)}</p>'}
      <form method="post" action="/dashboard/classrooms/feedback" class="stack">
        <input type="hidden" name="classroomId" value="$classroomId">
        <input type="hidden" name="assignmentId" value="$assignmentId">
        <input type="hidden" name="submissionId" value="${escape(submission['id'] as String)}">
        <label>Private Rückmeldung<textarea name="feedback" maxlength="5000" required></textarea></label>
        <button>Rückmeldung speichern</button>
      </form>
    </article>''').join()}
  </div>''';
}

String classroomMemberPage(Map<String, dynamic> classroom, UserAccount user) {
  final role = classroom['role'] as String;
  final manage = {'OWNER', 'ADMIN', 'TEACHER'}.contains(role)
      ? '<a href="https://benconnect.cyou/dashboard/classrooms/${escape(classroom['id'] as String)}">Klasse verwalten</a>'
      : '';
  return '''<!doctype html><html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Klassenbereich · ${escape(classroom['name'] as String)}</title><link rel="stylesheet" href="/style.css"></head>
    <body><main class="wrap stack"><h1>${escape(classroom['name'] as String)}</h1>
      <p>Angemeldet als ${escape(user.name)} · ${escape(role)}</p>
      <p><a href="/">Zur Klassenhomepage</a> $manage</p>
      <form method="post" action="/logout"><button>Abmelden</button></form>
    </main></body></html>''';
}
