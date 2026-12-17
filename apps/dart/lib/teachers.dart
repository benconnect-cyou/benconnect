import 'package:postgres/postgres.dart';

import 'data.dart';
import 'site.dart';

extension TeacherApplicationData on DataStore {
  Future<List<Map<String, dynamic>>> teacherApplicationOptions(String userId) =>
      rows(
        '''
    SELECT s.id, s.name FROM "School" s
    WHERE NOT EXISTS (SELECT 1 FROM "SchoolMember" sm
      WHERE sm."schoolId" = s.id AND sm."userId" = @userId
        AND sm.role IN ('TEACHER', 'ADMIN'))
    ORDER BY s.name LIMIT 100
  ''',
        {'userId': userId},
      );

  Future<List<Map<String, dynamic>>> teacherApplicationsForUser(
    String userId,
  ) => rows(
    '''
    SELECT s.name AS "schoolName", cast(a.status AS text) AS status,
      a."submittedAt", a."reviewedAt"
    FROM "TeacherApplication" a JOIN "School" s ON s.id = a."schoolId"
    WHERE a."userId" = @userId ORDER BY a."submittedAt" DESC LIMIT 100
  ''',
    {'userId': userId},
  );

  Future<List<Map<String, dynamic>>> verifiedTeacherSchools(String userId) =>
      rows(
        '''
    SELECT s.id, s.name FROM "SchoolMember" sm JOIN "School" s ON s.id = sm."schoolId"
    WHERE sm."userId" = @userId AND sm.role IN ('TEACHER', 'ADMIN')
    ORDER BY s.name LIMIT 100
  ''',
        {'userId': userId},
      );

  Future<String> submitTeacherApplication(
    String userId,
    Map<String, String> fields,
  ) async {
    final schoolId = fields['schoolId'] ?? '';
    final statement = (fields['statement'] ?? '').trim();
    if (schoolId.isEmpty ||
        schoolId.length > 128 ||
        statement.length < 20 ||
        statement.length > 1000)
      return 'invalid';
    final school = await rows(
      'SELECT id FROM "School" WHERE id = @schoolId LIMIT 1',
      {'schoolId': schoolId},
    );
    if (school.isEmpty) return 'missing';
    final verified = await rows(
      '''
      SELECT 1 FROM "SchoolMember" WHERE "schoolId" = @schoolId AND "userId" = @userId
        AND role IN ('TEACHER', 'ADMIN') LIMIT 1
    ''',
      {'schoolId': schoolId, 'userId': userId},
    );
    if (verified.isNotEmpty) return 'verified';
    final result = await rows(
      '''
      INSERT INTO "TeacherApplication" (id, "userId", "schoolId", statement)
      SELECT gen_random_uuid()::text, u.id, @schoolId, @statement FROM "User" u
      WHERE u.id = @userId AND u."emailVerified" = true
      ON CONFLICT ("userId", "schoolId") DO UPDATE SET
        statement = EXCLUDED.statement, status = 'PENDING', "submittedAt" = now(),
        "reviewedAt" = NULL, "reviewerId" = NULL
      WHERE "TeacherApplication".status = 'REJECTED'
      RETURNING id
    ''',
      {'userId': userId, 'schoolId': schoolId, 'statement': statement},
    );
    return result.isEmpty ? 'exists' : 'submitted';
  }

  Future<List<Map<String, dynamic>>> teacherApplicationsForReview(
    String adminId,
  ) => rows(
    '''
    SELECT a.id, u.name, u.email, s.name AS "schoolName", a.statement,
      a."submittedAt"
    FROM "TeacherApplication" a JOIN "User" u ON u.id = a."userId"
    JOIN "School" s ON s.id = a."schoolId"
    WHERE a.status = 'PENDING' AND EXISTS (SELECT 1 FROM "User" admin
      WHERE admin.id = @adminId AND admin."isAdmin" = true AND admin."emailVerified" = true)
    ORDER BY a."submittedAt", a.id LIMIT 100
  ''',
    {'adminId': adminId},
  );

  Future<bool> reviewTeacherApplication(
    String adminId,
    String applicationId,
    bool approve,
  ) async {
    if (applicationId.length > 128) return false;
    return pool.runTx((tx) async {
      final admin = await tx.execute(
        Sql.named('''
        SELECT 1 FROM "User" WHERE id = @adminId AND "isAdmin" = true
          AND "emailVerified" = true LIMIT 1
      '''),
        parameters: {'adminId': adminId},
      );
      if (admin.isEmpty) return false;
      final pending = await tx.execute(
        Sql.named('''
        SELECT "userId", "schoolId" FROM "TeacherApplication"
        WHERE id = @id AND status = 'PENDING'
          AND EXISTS (SELECT 1 FROM "User" applicant
            WHERE applicant.id = "TeacherApplication"."userId"
              AND applicant."emailVerified" = true)
        FOR UPDATE
      '''),
        parameters: {'id': applicationId},
      );
      if (pending.isEmpty) return false;
      final application = pending.first.toColumnMap();
      if (approve) {
        await tx.execute(
          Sql.named('''
          INSERT INTO "SchoolMember" ("schoolId", "userId", role)
          VALUES (@schoolId, @userId, 'TEACHER')
          ON CONFLICT ("schoolId", "userId") DO UPDATE SET
            role = CASE WHEN "SchoolMember".role = 'ADMIN' THEN "SchoolMember".role
              ELSE CAST('TEACHER' AS "SchoolRole") END
        '''),
          parameters: {
            'schoolId': application['schoolId'],
            'userId': application['userId'],
          },
        );
      }
      await tx.execute(
        Sql.named('''
        UPDATE "TeacherApplication" SET status = CAST(@status AS "TeacherApplicationStatus"),
          "reviewedAt" = now(), "reviewerId" = @adminId WHERE id = @id
      '''),
        parameters: {
          'status': approve ? 'APPROVED' : 'REJECTED',
          'adminId': adminId,
          'id': applicationId,
        },
      );
      return true;
    });
  }
}

String teacherApplicationPage(
  String? userName,
  List<Map<String, dynamic>> schools,
  List<Map<String, dynamic>> applications,
  List<Map<String, dynamic>> verified,
  String? result,
) {
  final statusMessage = switch (result) {
    'submitted' => 'Deine Bewerbung wurde eingereicht und wird geprüft.',
    'exists' => 'Für diese Schule liegt bereits eine Bewerbung vor.',
    'verified' =>
      'Du bist für diese Schule bereits als Lehrkraft freigeschaltet.',
    'invalid' || 'missing' => 'Bitte prüfe Schule und Begründung.',
    _ => null,
  };
  return '''<div class="stack narrow"><h1>Lehrer werden</h1>
    <p>Bewirb dich als Lehrkraft für eine vorhandene Schule. Ein BenConnect-Admin prüft deine Angaben. Die Freigabe erfolgt nicht automatisch anhand deiner E-Mail-Adresse.</p>
    ${statusMessage == null ? '' : '<p role="status">$statusMessage</p>'}
    ${verified.isEmpty ? '' : '<section class="card stack"><h2>Freigeschaltete Schulen</h2><ul>${verified.map((school) => '<li>${escape(school['name'] as String)}</li>').join()}</ul><a href="/dashboard/classrooms">Meine Klassen öffnen</a></section>'}
    ${applications.isEmpty ? '' : '<section class="card stack"><h2>Deine Bewerbungen</h2><ul>${applications.map((application) => '<li>${escape(application['schoolName'] as String)} · ${switch (application['status']) {
          'PENDING' => 'In Prüfung',
          'APPROVED' => 'Freigeschaltet',
          _ => 'Abgelehnt',
        }}</li>').join()}</ul></section>'}
    ${userName == null
      ? '<p><a class="button" href="/login?next=%2Flehrer">Anmelden, um dich zu bewerben</a></p>'
      : schools.isEmpty
      ? '<p>Derzeit steht keine weitere Schule für eine Bewerbung zur Verfügung. Falls deine Schule fehlt, kann sie zuerst einen Schulbereich beantragen.</p>'
      : '''
      <form method="post" action="/lehrer/apply" class="card stack">
        <h2>Bewerbung einreichen</h2><p>Angemeldet als ${escape(userName)}</p>
        <label>Schule<select name="schoolId" required>${schools.map((school) => '<option value="${escape(school['id'] as String)}">${escape(school['name'] as String)}</option>').join()}</select></label>
        <label>Deine Rolle und Qualifikation<textarea name="statement" minlength="20" maxlength="1000" required></textarea></label>
        <button>Bewerbung einreichen</button>
      </form>'''}
  </div>''';
}

String teacherAdminPage(
  List<Map<String, dynamic>> applications,
  String? result,
) =>
    '''
  <div class="stack"><h1>Lehrkräfte-Bewerbungen</h1><p><a href="/admin">Zur Verwaltung</a></p>
    ${result == null ? '' : '<p role="status">${result == 'saved' ? 'Entscheidung gespeichert.' : 'Entscheidung nicht möglich.'}</p>'}
    ${applications.isEmpty ? '<p>Keine offenen Bewerbungen.</p>' : applications.map((application) => '''<article class="card stack">
      <h2>${escape(application['name'] as String)} · ${escape(application['schoolName'] as String)}</h2>
      <p>${escape(application['email'] as String)}</p><p>${escape(application['statement'] as String)}</p>
      <form method="post" action="/admin/teachers" class="cluster">
        <input type="hidden" name="id" value="${escape(application['id'] as String)}">
        <button name="decision" value="approve">Freigeben</button>
        <button name="decision" value="reject" class="secondary">Ablehnen</button>
      </form>
    </article>''').join()}
  </div>''';
