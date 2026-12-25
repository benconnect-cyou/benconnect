import 'dart:io';

import 'package:postgres/postgres.dart';

import 'data.dart';
import 'website_ai.dart';

const tutorPageBaseHost = 'pages.finders.page';
const tutorPageMaxHtml = 200000;

// Namen, die Tutoren nicht frei wählen dürfen. Sie gehören zu Plattform,
// Infrastruktur oder anderen Diensten auf demselben Server.
const tutorPageReservedSlugs = {
  'admin',
  'api',
  'app',
  'assets',
  'auth',
  'beeps',
  'benconnect',
  'cdn',
  'dashboard',
  'donut',
  'finders',
  'info',
  'klassen',
  'login',
  'mail',
  'pages',
  'root',
  'static',
  'status',
  'support',
  'system',
  'www',
};

String? tutorPageSlugError(String slug) {
  if (slug.length < 2 ||
      slug.length > 63 ||
      !RegExp(r'^[a-z0-9](?:[a-z0-9-]*[a-z0-9])$').hasMatch(slug)) {
    return 'invalid_slug';
  }
  return tutorPageReservedSlugs.contains(slug) ? 'reserved_slug' : null;
}

String? tutorPageSlugFromHost(String host) {
  final name = host.toLowerCase().split(':').first;
  final suffix = '.$tutorPageBaseHost';
  if (!name.endsWith(suffix)) return null;
  final slug = name.substring(0, name.length - suffix.length);
  return tutorPageSlugError(slug) == null ? slug : null;
}

String tutorPageUrl(String slug) => 'https://$slug.$tutorPageBaseHost';

// Die Seiten stammen aus KI-Generierung und gelten als unvertrauenswürdig.
// Skripte sind verboten, Inhalte dürfen nur aus der eigenen Seite und
// einfachen Bild- und Schriftquellen geladen werden.
const tutorPageSecurityHeaders = {
  'Content-Security-Policy':
      "default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data: https:; "
      "font-src 'self' data: https:; media-src 'self' https:; base-uri 'none'; "
      "form-action 'none'; frame-ancestors 'none'",
  'X-Frame-Options': 'DENY',
  'Cross-Origin-Opener-Policy': 'same-origin',
  'Cross-Origin-Resource-Policy': 'same-site',
};

Future<WebsiteResult> _approvedTutorError(DataStore store, String userId) async {
  if (await store.tutorApplicationStatus(userId) != 'APPROVED') {
    return websiteError('tutor_required', 403);
  }
  return (status: 200, body: const <String, Object>{});
}

Future<WebsiteResult> publishTutorPage(
  DataStore store,
  String userId, {
  required String slug,
  required String requestKey,
}) async {
  final gate = await _approvedTutorError(store, userId);
  if (gate.status != 200) return gate;
  final slugError = tutorPageSlugError(slug);
  if (slugError != null) return websiteError(slugError, 422);
  try {
    final outcome = await store.pool.runTx((tx) async {
      final generation = await tx.execute(
        Sql.named('''
        SELECT html FROM "WebsiteGeneration"
        WHERE "userId" = @userId AND "requestKey" = @requestKey
          AND status = 'SUCCEEDED' AND html IS NOT NULL
      '''),
        parameters: {'userId': userId, 'requestKey': requestKey},
      );
      if (generation.isEmpty) return 'generation_not_found';
      final html = generation.first.toColumnMap()['html'] as String;
      if (html.isEmpty || html.length > tutorPageMaxHtml) {
        return 'generation_not_publishable';
      }
      await tx.execute(
        Sql.named('''
        INSERT INTO "TutorPage" ("userId", slug, html, "publishedAt", "updatedAt")
        VALUES (@userId, @slug, @html, now(), now())
        ON CONFLICT ("userId") DO UPDATE
          SET slug = EXCLUDED.slug, html = EXCLUDED.html, "updatedAt" = now()
      '''),
        parameters: {'userId': userId, 'slug': slug, 'html': html},
      );
      return 'published';
    });
    if (outcome != 'published') {
      return websiteError(
        outcome,
        outcome == 'generation_not_found' ? 404 : 409,
      );
    }
  } on ServerException catch (error) {
    // 23505: der Name ist bereits bei einem anderen Tutor vergeben.
    if (error.code == '23505') return websiteError('slug_taken', 409);
    rethrow;
  }
  return (
    status: 200,
    body: {'slug': slug, 'url': tutorPageUrl(slug)},
  );
}

Future<WebsiteResult> currentTutorPage(DataStore store, String userId) async {
  final gate = await _approvedTutorError(store, userId);
  if (gate.status != 200) return gate;
  final rows = await store.rows(
    'SELECT slug, "publishedAt" FROM "TutorPage" WHERE "userId" = @userId',
    {'userId': userId},
  );
  if (rows.isEmpty) return websiteError('page_not_found', 404);
  final slug = rows.first['slug'] as String;
  final publishedAt = rows.first['publishedAt'] as DateTime;
  return (
    status: 200,
    body: {
      'slug': slug,
      'url': tutorPageUrl(slug),
      'publishedAt': publishedAt.toUtc().toIso8601String(),
    },
  );
}

Future<WebsiteResult> unpublishTutorPage(DataStore store, String userId) async {
  final gate = await _approvedTutorError(store, userId);
  if (gate.status != 200) return gate;
  final removed = await store.rows(
    'DELETE FROM "TutorPage" WHERE "userId" = @userId RETURNING slug',
    {'userId': userId},
  );
  if (removed.isEmpty) return websiteError('page_not_found', 404);
  return (status: 200, body: const <String, Object>{'removed': true});
}

// Antwortet auf Anfragen an <slug>.pages.finders.page. Die Seite ist ohne Sitzung
// öffentlich lesbar und ändert nichts in der Datenbank.
Future<void> serveTutorPage(HttpRequest request, DataStore? store) async {
  final response = request.response;
  tutorPageSecurityHeaders.forEach(response.headers.set);
  response.headers.set('Cache-Control', 'public, max-age=60');
  if (request.method != 'GET' && request.method != 'HEAD') {
    response.statusCode = HttpStatus.methodNotAllowed;
    response.headers.set('Allow', 'GET, HEAD');
    await response.close();
    return;
  }
  final slug = tutorPageSlugFromHost(request.headers.host ?? '');
  if (slug == null) {
    response.statusCode = HttpStatus.notFound;
    await response.close();
    return;
  }
  if (store == null) {
    response.statusCode = HttpStatus.serviceUnavailable;
    await response.close();
    return;
  }
  final rows = await store.rows(
    'SELECT html FROM "TutorPage" WHERE slug = @slug',
    {'slug': slug},
  );
  if (rows.isEmpty) {
    response.statusCode = HttpStatus.notFound;
    response.headers.contentType = ContentType.html;
    response.write(
      '<!doctype html><html lang="de"><meta charset="utf-8"><title>Nicht gefunden</title><h1>Seite nicht gefunden</h1></html>',
    );
    await response.close();
    return;
  }
  response.headers.contentType = ContentType.html;
  if (request.method == 'GET') {
    response.write(rows.first['html'] as String);
  }
  await response.close();
}
