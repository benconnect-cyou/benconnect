import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:mime/mime.dart';

import '../lib/data.dart';
import '../lib/calendar.dart';
import '../lib/classrooms.dart';
import '../lib/tutor_pages.dart';
import '../lib/teachers.dart';
import '../lib/api.dart';
import '../lib/mail.dart';
import '../lib/logo.dart';
import '../lib/site.dart';
import '../lib/views.dart';

bool englishRequest(HttpRequest request) =>
    request.uri.queryParameters['lang'] == 'en' ||
    (request.uri.queryParameters['lang'] != 'de' &&
        request.cookies.any(
          (cookie) => cookie.name == 'language' && cookie.value == 'en',
        ));

bool allowAuthAttempt(
  Map<String, List<DateTime>> attempts,
  HttpRequest request,
  String action,
  int limit,
) {
  final now = DateTime.now();
  attempts.removeWhere((_, times) {
    times.removeWhere(
      (time) => now.difference(time) > const Duration(minutes: 1),
    );
    return times.isEmpty;
  });
  final client =
      request.headers.value('x-benconnect-client-ip') ??
      request.connectionInfo?.remoteAddress.address ??
      'unknown';
  final key = '$action:$client';
  final times = attempts.putIfAbsent(key, () => []);
  if (times.length >= limit) return false;
  times.add(now);
  return true;
}

Future<Map<String, String>> formFields(
  HttpRequest request, {
  int maxBytes = 16 * 1024,
}) async {
  if (request.headers.contentType?.mimeType !=
      'application/x-www-form-urlencoded') {
    throw const FormatException('Unsupported form encoding');
  }
  final body = BytesBuilder(copy: false);
  await for (final chunk in request) {
    body.add(chunk);
    if (body.length > maxBytes) throw const HttpException('Form too large');
  }
  return Uri.splitQueryString(utf8.decode(body.takeBytes()));
}

Future<
  ({
    String assignmentId,
    String text,
    String filename,
    String mime,
    Uint8List bytes,
  })
>
classroomUpload(HttpRequest request) async {
  final contentType = request.headers.contentType;
  final boundary = contentType?.parameters['boundary'];
  if (contentType?.mimeType != 'multipart/form-data' ||
      boundary == null ||
      boundary.length > 200 ||
      request.contentLength > 11 * 1024 * 1024) {
    throw const FormatException('Invalid upload');
  }
  var total = 0;
  var assignmentId = '';
  var answer = '';
  var filename = '';
  var mime = '';
  var file = Uint8List(0);
  var fileCount = 0;
  await for (final part in request.cast<List<int>>().transform(
    MimeMultipartTransformer(boundary),
  )) {
    final disposition = part.headers['content-disposition'] ?? '';
    final field = RegExp(r'name="([^"]+)"').firstMatch(disposition)?.group(1);
    final body = BytesBuilder(copy: false);
    await for (final chunk in part) {
      total += chunk.length;
      if (total > 11 * 1024 * 1024)
        throw const HttpException('Upload too large');
      body.add(chunk);
    }
    final bytes = body.takeBytes();
    if (field == 'assignmentId') {
      assignmentId = utf8.decode(bytes);
    } else if (field == 'text') {
      answer = utf8.decode(bytes);
    } else if (field == 'file') {
      fileCount++;
      filename =
          RegExp(r'filename="([^"]*)"').firstMatch(disposition)?.group(1) ?? '';
      mime =
          part.headers['content-type']?.split(';').first.trim().toLowerCase() ??
          '';
      file = bytes;
    }
  }
  filename = filename.split(RegExp(r'[/\\]')).last.trim();
  if (fileCount != 1 ||
      assignmentId.length > 128 ||
      answer.length > 12000 ||
      filename.isEmpty ||
      filename.length > 120 ||
      file.isEmpty ||
      file.length > 10 * 1024 * 1024 ||
      filename.codeUnits.any((unit) => unit < 32 || unit == 127)) {
    throw const FormatException('Invalid file');
  }
  final lower = filename.toLowerCase();
  final valid =
      (mime == 'application/pdf' &&
          lower.endsWith('.pdf') &&
          file.length >= 5 &&
          utf8.decode(file.sublist(0, 5)) == '%PDF-') ||
      (mime == 'image/png' &&
          lower.endsWith('.png') &&
          file.length >= 8 &&
          file[0] == 137 &&
          file[1] == 80 &&
          file[2] == 78 &&
          file[3] == 71 &&
          file[4] == 13 &&
          file[5] == 10 &&
          file[6] == 26 &&
          file[7] == 10) ||
      (mime == 'image/jpeg' &&
          (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) &&
          file.length >= 3 &&
          file[0] == 255 &&
          file[1] == 216 &&
          file[2] == 255) ||
      (mime == 'text/plain' &&
          lower.endsWith('.txt') &&
          (() {
            try {
              utf8.decode(file);
              return true;
            } catch (_) {
              return false;
            }
          })());
  if (!valid) throw const FormatException('Unsupported file');
  return (
    assignmentId: assignmentId,
    text: answer,
    filename: filename,
    mime: mime,
    bytes: file,
  );
}

void sendClassroomFile(HttpResponse response, Map<String, dynamic>? file) {
  if (file == null) {
    response.statusCode = HttpStatus.notFound;
    return;
  }
  response.headers.contentType = ContentType.parse(file['mimeType'] as String);
  response.headers.set(
    'Content-Disposition',
    "attachment; filename=download; filename*=UTF-8''${Uri.encodeComponent(file['filename'] as String)}",
  );
  response.headers.set('Cache-Control', 'private, no-store');
  response.headers.set('X-Content-Type-Options', 'nosniff');
  response.add(file['content'] as List<int>);
}

void redirect(HttpResponse response, String location) {
  response.statusCode = HttpStatus.seeOther;
  response.headers.set(HttpHeaders.locationHeader, location);
}

String? safeLoginReturn(String? value) {
  if (value == null ||
      value.length > 512 ||
      !value.startsWith('/') ||
      value.startsWith('//') ||
      value.contains('\\') ||
      value.contains('#') ||
      value.codeUnits.any((unit) => unit < 32 || unit == 127))
    return null;
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.hasAuthority ||
      uri.scheme.isNotEmpty ||
      uri.path.contains('\\'))
    return null;
  final path = uri.path;
  if (path == '/Tutor' ||
      path == '/lehrer' ||
      path == '/dashboard' ||
      path.startsWith('/dashboard/') ||
      path == '/provider' ||
      path.startsWith('/provider/') ||
      path == '/admin' ||
      path.startsWith('/admin/'))
    return uri.toString();
  if (path == '/classroom-auth/start' &&
      classroomSlugError(uri.queryParameters['slug'] ?? '') == null &&
      RegExp(r'^[A-Za-z0-9_-]{43}$')
          .hasMatch(uri.queryParameters['state'] ?? '') &&
      safeClassroomPath(uri.queryParameters['next']) != null)
    return uri.toString();
  return null;
}

String loginLocation({String? next, String? status}) {
  final destination = safeLoginReturn(next);
  return Uri(
    path: '/login',
    queryParameters: {
      if (destination != null) 'next': destination,
      if (status != null) 'status': status,
    },
  ).toString();
}

String? apiBearerToken(HttpRequest request) =>
    RegExp(r'^Bearer ([A-Za-z0-9_-]{43})$', caseSensitive: false)
        .firstMatch(
          request.headers.value(HttpHeaders.authorizationHeader) ?? '',
        )
        ?.group(1);

Future<void> main(List<String> args) async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final host = Platform.environment['HOST'] ?? '127.0.0.1';
  final content = jsonDecode(
    await File('web/content.json').readAsString(),
  ) as Map<String, dynamic>;
  const legalPages = ['imprint', 'privacy', 'terms'];
  final germanLegal = {
    for (final name in legalPages)
      name: await File('web/legal/de/$name.txt').readAsString(),
  };
  (content['de'] as Map<String, dynamic>)['legal'] = germanLegal;
  (content['en'] as Map<String, dynamic>)['legal'] = {
    for (final name in legalPages)
      name: translatePublicLegalDetails(
        name,
        await File('web/legal/en/$name.txt').readAsString(),
        germanLegal,
      ),
  };
  final tutorAgreement = tutorAgreementPage(
    await File('web/legal/de/tutorenvereinbarung.txt').readAsString(),
  );
  final stylesheet = await File('web/style.css').readAsString();
  final logoBytes = await File('web/brand/logo.webp').readAsBytes();
  final databaseUrl = Platform.environment['DATABASE_URL'];
  final authSecret = Platform.environment['BETTER_AUTH_SECRET'];
  final store =
      databaseUrl != null && authSecret != null && authSecret.length >= 32
      ? DataStore(databaseUrl, authSecret)
      : null;
  final mail = MailService.fromEnvironment();
  final registrationEnabled =
      Platform.environment['ENABLE_REGISTRATION'] == 'true' &&
      Platform.environment['ENABLE_EMAIL_OTP'] == 'true';
  final authAttempts = <String, List<DateTime>>{};
  final server = await HttpServer.bind(host, port);
  stdout.writeln('BenConnect Dart listening on http://$host:$port');
  await for (final request in server) {
    final path = request.uri.path;
    final english = englishRequest(request);
    final response = request.response;
    try {
      response.headers.set('X-Content-Type-Options', 'nosniff');
      response.headers.set(
        'Referrer-Policy',
        'strict-origin-when-cross-origin',
      );
      response.headers.set('Cache-Control', 'private, no-store');
      final requestHost = request.headers.host ?? '';
      if (requestHost
          .toLowerCase()
          .split(':')
          .first
          .endsWith('.$tutorPageBaseHost')) {
        await serveTutorPage(request, store);
        continue;
      }
      if (requestHost == classroomBaseHost ||
          requestHost.endsWith('.$classroomBaseHost')) {
        final slug = classroomSlugFromHost(requestHost);
        final next =
            safeClassroomPath(request.uri.queryParameters['next']) ??
            '/dashboard';
        final knownClassroom = slug == null || store == null
            ? null
            : await store.publicClassroom(slug);
        if (requestHost == classroomBaseHost &&
            path == '/' &&
            request.method == 'GET') {
          redirect(response, 'https://benconnect.cyou/dashboard/classrooms');
        } else if (slug == null || store == null || knownClassroom == null) {
          response.statusCode = slug == null
              ? HttpStatus.notFound
              : store == null
              ? HttpStatus.serviceUnavailable
              : HttpStatus.notFound;
        } else if (path == '/login' && request.method == 'GET') {
          final user = await store.currentUser(request);
          if (user != null) {
            redirect(response, next);
          } else {
            final state = newClassroomState();
            response.cookies.add(
              Cookie('__Host-benconnect-classroom-state', state)
                ..path = '/'
                ..httpOnly = true
                ..secure = true
                ..sameSite = SameSite.lax
                ..maxAge = 120,
            );
            redirect(
              response,
              Uri.https('benconnect.cyou', '/classroom-auth/start', {
                'slug': slug,
                'state': state,
                'next': next,
              }).toString(),
            );
          }
        } else if (path == '/auth/callback' && request.method == 'GET') {
          final state = request.uri.queryParameters['state'] ?? '';
          final cookieState = request.cookies
              .where(
                (cookie) => cookie.name == '__Host-benconnect-classroom-state',
              )
              .firstOrNull
              ?.value;
          response.headers.set('Referrer-Policy', 'no-referrer');
          response.cookies.add(
            Cookie('__Host-benconnect-classroom-state', '')
              ..path = '/'
              ..httpOnly = true
              ..secure = true
              ..sameSite = SameSite.lax
              ..maxAge = 0,
          );
          final authenticated =
              cookieState == state &&
              await store.consumeClassroomAuthCode(
                slug,
                request.uri.queryParameters['code'] ?? '',
                state,
                response,
              );
          if (authenticated) {
            redirect(response, next);
          } else {
            response.statusCode = HttpStatus.forbidden;
          }
        } else if (path == '/logout' && request.method == 'POST') {
          if (request.headers.value('origin') != classroomUrl(slug)) {
            response.statusCode = HttpStatus.forbidden;
          } else {
            await store.signOut(request);
            redirect(response, '/');
          }
        } else if (path.startsWith('/dateien/') && request.method == 'GET') {
          final user = await store.currentUser(request);
          final classroom = await store.publicClassroom(slug);
          final file = user == null || classroom == null
              ? null
              : await store.classroomFile(
                  user.id,
                  path.substring('/dateien/'.length),
                  classroomId: classroom['id'] as String,
                );
          sendClassroomFile(response, file);
        } else if (path == '/abgabe' && request.method == 'POST') {
          if (request.headers.value('origin') != classroomUrl(slug)) {
            response.statusCode = HttpStatus.forbidden;
          } else if (!allowAuthAttempt(
            authAttempts,
            request,
            'classroom-submission',
            10,
          )) {
            response.statusCode = HttpStatus.tooManyRequests;
          } else {
            final user = await store.currentUser(request);
            if (user == null) {
              redirect(response, '/login?next=%2Fhausaufgaben');
            } else {
              final classroom = await store.publicClassroom(slug);
              var assignmentId = '';
              var result = 'invalid';
              try {
                if (request.headers.contentType?.mimeType ==
                    'multipart/form-data') {
                  final upload = await classroomUpload(request);
                  assignmentId = upload.assignmentId;
                  result = classroom == null
                      ? 'forbidden'
                      : await store.submitClassroomFile(
                          user.id,
                          classroom['id'] as String,
                          assignmentId,
                          upload.text,
                          upload.filename,
                          upload.mime,
                          upload.bytes,
                        );
                } else {
                  final fields = await formFields(request);
                  assignmentId = fields['assignmentId'] ?? '';
                  result = classroom == null
                      ? 'forbidden'
                      : await store.submitClassroomText(
                          user.id,
                          classroom['id'] as String,
                          assignmentId,
                          fields['text'] ?? '',
                        );
                }
              } on FormatException {
                response.statusCode = HttpStatus.badRequest;
                await response.close();
                continue;
              } on HttpException {
                response.statusCode = HttpStatus.requestEntityTooLarge;
                await response.close();
                continue;
              }
              redirect(
                response,
                result == 'forbidden' || assignmentId.length > 128
                    ? '/hausaufgaben'
                    : Uri(
                        path: '/hausaufgaben/$assignmentId',
                        queryParameters: {'result': result},
                      ).toString(),
              );
            }
          }
        } else if (path == '/dashboard' && request.method == 'GET') {
          final user = await store.currentUser(request);
          if (user == null) {
            redirect(response, '/login?next=%2Fdashboard');
          } else {
            final classroom = await store.publicClassroom(slug);
            final membership = classroom == null
                ? null
                : await store.managedClassroom(
                    user.id,
                    classroom['id'] as String,
                  );
            response.headers.contentType = ContentType.html;
            response.statusCode = membership == null
                ? HttpStatus.forbidden
                : 200;
            response.write(
              membership == null
                  ? '<!doctype html><html lang="de"><meta charset="utf-8"><h1>Kein Klassenzugang</h1></html>'
                  : classroomMemberPage(membership, user),
            );
          }
        } else if (path.startsWith('/hausaufgaben/') &&
            request.method == 'GET') {
          final classroom = await store.publicClassroom(slug);
          final assignmentId = path.substring('/hausaufgaben/'.length);
          final user = await store.currentUser(request);
          final membership = classroom == null || user == null
              ? null
              : await store.managedClassroom(
                  user.id,
                  classroom['id'] as String,
                );
          final assignment =
              classroom == null || classroom['status'] != 'ACTIVE'
              ? null
              : await store.classroomAssignment(
                  classroom['id'] as String,
                  assignmentId,
                  user?.id,
                );
          if (assignment == null) {
            response.statusCode = HttpStatus.notFound;
          } else {
            final submission = user == null || membership?['role'] != 'STUDENT'
                ? null
                : await store.ownClassroomSubmission(
                    user.id,
                    classroom!['id'] as String,
                    assignmentId,
                  );
            response.headers.contentType = ContentType.html;
            final files = submission == null
                ? <Map<String, dynamic>>[]
                : await store.classroomSubmissionFiles(
                    submission['id'] as String,
                  );
            response.write(
              classroomAssignmentPage(
                assignment,
                membership,
                submission,
                request.uri.queryParameters['result'],
                files,
              ),
            );
          }
        } else if (request.method != 'GET' && request.method != 'HEAD') {
          response.statusCode = HttpStatus.methodNotAllowed;
        } else if (path == '/style.css') {
          response.headers.contentType = ContentType(
            'text',
            'css',
            charset: 'utf-8',
          );
          response.write(stylesheet);
        } else {
          final classroom = await store.publicClassroom(slug);
          if (classroom == null ||
              !{'/', '/nachrichten', '/hausaufgaben'}.contains(path)) {
            response.statusCode = HttpStatus.notFound;
            response.headers.contentType = ContentType.html;
            response.write(
              '<!doctype html><html lang="de"><meta charset="utf-8"><title>Klasse nicht gefunden</title><h1>Klasse nicht gefunden</h1></html>',
            );
          } else {
            final classroomId = classroom['id'] as String;
            final user = await store.currentUser(request);
            final announcements = path == '/nachrichten' || path == '/'
                ? await store.visibleClassroomAnnouncements(
                    classroomId,
                    user?.id,
                  )
                : <Map<String, dynamic>>[];
            final assignments = path == '/hausaufgaben' || path == '/'
                ? await store.visibleClassroomAssignments(classroomId, user?.id)
                : <Map<String, dynamic>>[];
            response.headers.contentType = ContentType.html;
            response.statusCode = classroom['status'] == 'ACTIVE'
                ? 200
                : classroom['status'] == 'ARCHIVED'
                ? 200
                : 503;
            response.write(
              classroomPublicPage(classroom, path, announcements, assignments),
            );
          }
        }
        await response.close();
        continue;
      }
      if (requestHost != 'benconnect.cyou' &&
          requestHost != 'www.benconnect.cyou' &&
          requestHost != '127.0.0.1' &&
          requestHost != 'localhost') {
        response.statusCode = HttpStatus.misdirectedRequest;
        await response.close();
        continue;
      }
      if (path == '/classroom-board.js' && request.method == 'GET') {
        response.headers.contentType = ContentType(
          'application',
          'javascript',
          charset: 'utf-8',
        );
        response.write(await File('web/classroom-board.js').readAsString());
        await response.close();
        continue;
      }
      if (path.startsWith('/dashboard/classroom-files/') &&
          request.method == 'GET' &&
          store != null) {
        final user = await store.currentUser(request);
        sendClassroomFile(
          response,
          user == null
              ? null
              : await store.classroomFile(
                  user.id,
                  path.substring('/dashboard/classroom-files/'.length),
                ),
        );
        await response.close();
        continue;
      }
      if (path == '/classroom-auth/start' &&
          request.method == 'GET' &&
          store != null) {
        final slug = request.uri.queryParameters['slug'] ?? '';
        final state = request.uri.queryParameters['state'] ?? '';
        final next = safeClassroomPath(request.uri.queryParameters['next']);
        if (classroomSlugError(slug) != null ||
            !RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(state) ||
            next == null) {
          response.statusCode = HttpStatus.badRequest;
        } else if (!allowAuthAttempt(
          authAttempts,
          request,
          'classroom-auth',
          20,
        )) {
          response.statusCode = HttpStatus.tooManyRequests;
        } else {
          final user = await store.currentUser(request);
          if (user == null) {
            redirect(response, loginLocation(next: request.uri.toString()));
          } else {
            final code = await store.createClassroomAuthCode(
              slug,
              user.id,
              state,
            );
            if (code.isEmpty) {
              response.statusCode = HttpStatus.notFound;
            } else {
              redirect(
                response,
                Uri.https('$slug.$classroomBaseHost', '/auth/callback', {
                  'code': code,
                  'state': state,
                  'next': next,
                }).toString(),
              );
            }
          }
        }
        await response.close();
        continue;
      }
      if (path == '/health') {
        response.headers.contentType = ContentType.json;
        response.write(
          jsonEncode({
            'status': 'ok',
            'runtime': 'dart',
            'databaseConfigured': store != null,
          }),
        );
      } else if (path == '/api/health' || path == '/api/metrics') {
        final start = DateTime.now();
        var ready = false;
        if (store != null) {
          try {
            await store.rows('SELECT 1').timeout(const Duration(seconds: 5));
            ready = true;
          } catch (_) {
            /* Readiness is false. */
          }
        }
        final latency = ready
            ? DateTime.now().difference(start).inMilliseconds
            : null;
        if (path == '/api/health') {
          response.statusCode = ready ? 200 : 503;
          response.headers.contentType = ContentType.json;
          response.write(jsonEncode({'ready': ready, 'latencyMs': latency}));
        } else {
          response.headers.contentType = ContentType(
            'text',
            'plain',
            charset: 'utf-8',
          );
          response.headers.set(
            'Content-Type',
            'text/plain; version=0.0.4; charset=utf-8',
          );
          response.write(
            '# HELP benconnect_database_ready PostgreSQL connection and query succeeded\n'
            '# TYPE benconnect_database_ready gauge\n'
            'benconnect_database_ready ${ready ? 1 : 0}\n'
            '${latency == null ? '' : '# TYPE benconnect_database_probe_duration_seconds gauge\nbenconnect_database_probe_duration_seconds ${latency / 1000}\n'}',
          );
        }
      } else if (path == '/style.css') {
        response.headers.contentType = ContentType(
          'text',
          'css',
          charset: 'utf-8',
        );
        response.write(stylesheet);
      } else if (path == '/brand/logo.webp') {
        response.headers.contentType = ContentType('image', 'webp');
        response.headers.set('Cache-Control', 'public, max-age=86400');
        response.add(logoBytes);
      } else if (path == '/robots.txt') {
        response.headers.contentType = ContentType.text;
        response.write(
          'User-agent: *\nAllow: /\nDisallow: /dashboard\nDisallow: /provider\nDisallow: /api\nDisallow: /reset-password\nSitemap: https://benconnect.cyou/sitemap.xml\n',
        );
      } else if (path == '/sitemap.xml') {
        final pages =
            ((content['de'] as Map<String, dynamic>)['pages']
                    as Map<String, dynamic>)
                .keys
                .where(
                  (page) => !{
                    'login',
                    'register',
                    'forgot-password',
                    'reset-password',
                  }.contains(page),
                );
        response.headers.contentType = ContentType(
          'application',
          'xml',
          charset: 'utf-8',
        );
        response.write(
          '<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
          '<url><loc>https://benconnect.cyou/</loc></url>${pages.map((page) => '<url><loc>https://benconnect.cyou/$page</loc></url>').join()}</urlset>',
        );
      } else if (path == '/api/v1/content' && request.method == 'GET') {
        response.headers.contentType = ContentType.json;
        response.write(encodeApi(content[english ? 'en' : 'de']));
      } else if (path == '/api/classrooms/check-slug' &&
          request.method == 'GET' &&
          store != null) {
        final slug = request.uri.queryParameters['slug'] ?? '';
        response.headers.contentType = ContentType.json;
        if (!allowAuthAttempt(
          authAttempts,
          request,
          'classroom-check-slug',
          60,
        )) {
          response.statusCode = HttpStatus.tooManyRequests;
          response.write(encodeApi(apiError('rate_limited', 429).body));
        } else {
          response.write(
            jsonEncode({
              'slug': slug,
              'valid': classroomSlugError(slug) == null,
              'available': await store.classroomSlugAvailable(slug),
              'suggestions': await store.classroomSlugSuggestions(slug),
              'url': classroomSlugError(slug) == null
                  ? classroomUrl(slug)
                  : null,
            }),
          );
        }
      } else if (path.startsWith('/api/public/classrooms/') &&
          request.method == 'GET' &&
          store != null) {
        final segments = path.split('/');
        final slug = segments.length >= 5 ? segments[4] : '';
        response.headers.contentType = ContentType.json;
        if (classroomSlugError(slug) != null || segments.length > 6) {
          response.statusCode = HttpStatus.notFound;
          response.write(encodeApi(apiError('not_found', 404).body));
        } else {
          final classroom = await store.publicClassroom(slug);
          if (classroom == null || classroom['status'] != 'ACTIVE') {
            response.statusCode = HttpStatus.notFound;
            response.write(encodeApi(apiError('not_found', 404).body));
          } else if (segments.length == 5) {
            response.write(
              encodeApi({
                'slug': classroom['slug'],
                'name': classroom['name'],
                'description': classroom['description'],
                'welcomeText': classroom['welcomeText'],
                'schoolYear': classroom['schoolYear'],
                'grade': classroom['grade'],
                'accentColor': classroom['accentColor'],
                'schoolName': classroom['schoolName'],
              }),
            );
          } else if (segments[5] == 'announcements') {
            response.write(
              encodeApi(
                await store.publicClassroomAnnouncements(
                  classroom['id'] as String,
                ),
              ),
            );
          } else if (segments[5] == 'assignments') {
            response.write(
              encodeApi(
                await store.publicClassroomAssignments(
                  classroom['id'] as String,
                ),
              ),
            );
          } else {
            response.statusCode = HttpStatus.notFound;
            response.write(encodeApi(apiError('not_found', 404).body));
          }
        }
      } else if ((path == '/api/classrooms' ||
              path.startsWith('/api/classrooms/')) &&
          store != null) {
        response.headers.contentType = ContentType.json;
        final bearer = apiBearerToken(request);
        final user = bearer == null
            ? await store.currentUser(request)
            : await store.userForNativeToken(bearer);
        if (user == null ||
            request.headers.value(HttpHeaders.authorizationHeader) != null &&
                bearer == null) {
          response.statusCode = HttpStatus.unauthorized;
          response.write(encodeApi(apiError('unauthenticated', 401).body));
        } else if (request.method == 'GET' && path == '/api/classrooms') {
          response.write(encodeApi(await store.myClassrooms(user.id)));
        } else if (request.method == 'GET' &&
            path.startsWith('/api/classrooms/')) {
          final id = path.substring('/api/classrooms/'.length);
          final classroom = await store.managedClassroom(user.id, id);
          if (classroom == null) {
            response.statusCode = HttpStatus.notFound;
            response.write(encodeApi(apiError('not_found', 404).body));
          } else {
            response.write(encodeApi(classroom));
          }
        } else if (request.method == 'POST' && path == '/api/classrooms') {
          if (bearer == null &&
              request.headers.value('origin') !=
                  Platform.environment['APP_ORIGIN']) {
            response.statusCode = HttpStatus.forbidden;
            response.write(encodeApi(apiError('invalid_origin', 403).body));
          } else if (!allowAuthAttempt(
            authAttempts,
            request,
            'classroom-api-create',
            5,
          )) {
            response.statusCode = HttpStatus.tooManyRequests;
            response.write(encodeApi(apiError('rate_limited', 429).body));
          } else {
            Object? payload;
            try {
              payload = await boundedJson(request, 16384);
            } catch (_) {
              payload = null;
            }
            final fields = apiFields(payload);
            if (fields == null) {
              response.statusCode = HttpStatus.unprocessableEntity;
              response.write(encodeApi(apiError('invalid_request', 422).body));
            } else {
              final result = await store.createClassroom(user.id, fields);
              if (result == 'invalid' ||
                  result == 'forbidden' ||
                  result == 'taken') {
                response.statusCode = result == 'invalid'
                    ? 422
                    : result == 'taken'
                    ? 409
                    : 403;
                response.write(
                  encodeApi(apiError(result, response.statusCode).body),
                );
              } else {
                response.statusCode = HttpStatus.created;
                response.write(
                  encodeApi({'slug': result, 'url': classroomUrl(result)}),
                );
              }
            }
          }
        } else {
          response.statusCode = HttpStatus.methodNotAllowed;
          response.write(encodeApi(apiError('method_not_allowed', 405).body));
        }
      } else if (path == '/api/v1/partners' &&
          request.method == 'GET' &&
          store != null) {
        response.headers.contentType = ContentType.json;
        response.write(encodeApi(await store.partnerProfiles()));
      } else if (path.startsWith('/api/v1') && store == null) {
        response.headers.contentType = ContentType.json;
        response.statusCode = HttpStatus.serviceUnavailable;
        response.write(encodeApi(apiError('unavailable', 503).body));
      } else if (path.startsWith('/api/v1/native/auth/') && store != null) {
        response.headers.contentType = ContentType.json;
        response.headers.set('Cache-Control', 'no-store');
        final bearer = apiBearerToken(request);
        if (path == '/api/v1/native/auth/token' && request.method == 'POST') {
          if (!allowAuthAttempt(authAttempts, request, 'native-sign-in', 10)) {
            response.statusCode = HttpStatus.tooManyRequests;
            response.write(encodeApi(apiError('rate_limited', 429).body));
          } else {
            Object? payload;
            try {
              payload = await boundedJson(request, 4096);
            } catch (_) {
              payload = null;
            }
            final fields = apiFields(payload);
            if (fields == null ||
                fields.length != 2 ||
                fields['email'] == null ||
                fields['password'] == null ||
                fields['email']!.length > 254 ||
                fields['password']!.length > 128) {
              response.statusCode = HttpStatus.unprocessableEntity;
              response.write(
                encodeApi(apiError('invalid_credentials', 422).body),
              );
            } else {
              final session = await store.createAppSession(
                fields['email']!,
                fields['password']!,
                userAgent: request.headers.value(HttpHeaders.userAgentHeader),
                native: true,
              );
              if (session == null) {
                response.statusCode = HttpStatus.unauthorized;
                response.write(
                  encodeApi(apiError('invalid_credentials', 401).body),
                );
              } else {
                response.write(
                  encodeApi({
                    'accessToken': session.token,
                    'tokenType': 'Bearer',
                    'expiresIn': 604800,
                    'user': {
                      'id': session.user.id,
                      'name': session.user.name,
                      'email': session.user.email,
                      'isAdmin': session.user.isAdmin,
                    },
                  }),
                );
              }
            }
          }
        } else if (path == '/api/v1/native/auth/me' &&
            request.method == 'GET') {
          final user = bearer == null
              ? null
              : await store.userForNativeToken(bearer);
          if (user == null) {
            response.statusCode = HttpStatus.unauthorized;
            response.write(encodeApi(apiError('unauthenticated', 401).body));
          } else {
            response.write(
              encodeApi({
                'user': {
                  'id': user.id,
                  'name': user.name,
                  'email': user.email,
                  'isAdmin': user.isAdmin,
                },
              }),
            );
          }
        } else if (path == '/api/v1/native/auth/revoke' &&
            request.method == 'POST') {
          final user = bearer == null
              ? null
              : await store.userForNativeToken(bearer);
          if (user == null) {
            response.statusCode = HttpStatus.unauthorized;
            response.write(encodeApi(apiError('unauthenticated', 401).body));
          } else {
            await store.revokeNativeToken(bearer!);
            response.statusCode = HttpStatus.noContent;
          }
        } else if (request.method == 'POST' &&
            {
              '/api/v1/native/auth/register/start',
              '/api/v1/native/auth/register/verify',
              '/api/v1/native/auth/password/forgot',
              '/api/v1/native/auth/password/reset',
            }.contains(path)) {
          final sendMail = path.endsWith('/start') || path.endsWith('/forgot');
          if (sendMail &&
              (!allowAuthAttempt(authAttempts, request, path, 5) ||
                  mail == null ||
                  path.endsWith('/start') && !registrationEnabled)) {
            response.statusCode =
                mail == null || path.endsWith('/start') && !registrationEnabled
                ? HttpStatus.serviceUnavailable
                : HttpStatus.tooManyRequests;
            response.write(
              encodeApi(
                apiError(
                  response.statusCode == 429 ? 'rate_limited' : 'unavailable',
                  response.statusCode,
                ).body,
              ),
            );
          } else {
            Object? payload;
            try {
              payload = await boundedJson(request, 4096);
            } catch (_) {
              payload = null;
            }
            final fields = apiFields(payload);
            if (fields == null) {
              response.statusCode = HttpStatus.unprocessableEntity;
              response.write(encodeApi(apiError('invalid_request', 422).body));
            } else {
              final result = switch (path) {
                '/api/v1/native/auth/register/start' =>
                  await store.beginRegistration(fields, english, mail!),
                '/api/v1/native/auth/register/verify' =>
                  await store.finishRegistration(fields),
                '/api/v1/native/auth/password/forgot' =>
                  await store.requestPasswordReset(
                    fields['email'] ?? '',
                    english,
                    mail!,
                    Platform.environment['APP_ORIGIN'] ?? '',
                  ),
                _ => await store.resetPassword(fields),
              };
              response.statusCode = result == 'invalid'
                  ? HttpStatus.unprocessableEntity
                  : 200;
              response.write(encodeApi({'result': result}));
            }
          }
        } else {
          response.statusCode = HttpStatus.notFound;
          response.write(encodeApi(apiError('not_found', 404).body));
        }
      } else if (path.startsWith('/api/v1/auth/') && store != null) {
        response.headers.contentType = ContentType.json;
        response.headers.set('Cache-Control', 'private, no-store');
        if (request.method == 'POST' &&
            request.headers.value('origin') !=
                Platform.environment['APP_ORIGIN']) {
          response.statusCode = HttpStatus.forbidden;
          response.write(encodeApi(apiError('invalid_origin', 403).body));
        } else if (path == '/api/v1/auth/session' && request.method == 'GET') {
          final user = await store.currentUser(request);
          if (user == null) {
            response.statusCode = HttpStatus.unauthorized;
            response.write(encodeApi(apiError('unauthenticated', 401).body));
          } else {
            response.write(
              encodeApi({
                'user': {
                  'id': user.id,
                  'name': user.name,
                  'email': user.email,
                  'emailVerified': true,
                  'isAdmin': user.isAdmin,
                },
              }),
            );
          }
        } else if (path == '/api/v1/auth/sign-in' && request.method == 'POST') {
          if (!allowAuthAttempt(authAttempts, request, 'api-sign-in', 10)) {
            response.statusCode = HttpStatus.tooManyRequests;
            response.write(encodeApi(apiError('rate_limited', 429).body));
          } else {
            Object? payload;
            try {
              payload = await boundedJson(request, 4096);
            } catch (_) {
              payload = null;
            }
            if (payload is! Map<String, dynamic> ||
                payload.length != 2 ||
                payload['email'] is! String ||
                payload['password'] is! String ||
                (payload['email'] as String).length > 254 ||
                (payload['password'] as String).length > 128) {
              response.statusCode = HttpStatus.unprocessableEntity;
              response.write(
                encodeApi(apiError('invalid_credentials', 422).body),
              );
            } else {
              final user = await store.signIn(
                payload['email'] as String,
                payload['password'] as String,
                response,
              );
              if (user == null) {
                response.statusCode = HttpStatus.unauthorized;
                response.write(
                  encodeApi(apiError('invalid_credentials', 401).body),
                );
              } else {
                response.write(
                  encodeApi({
                    'user': {
                      'id': user.id,
                      'name': user.name,
                      'email': user.email,
                      'emailVerified': true,
                      'isAdmin': user.isAdmin,
                    },
                  }),
                );
              }
            }
          }
        } else if (path == '/api/v1/auth/sign-out' &&
            request.method == 'POST') {
          await store.signOut(request);
          response.statusCode = HttpStatus.noContent;
        } else {
          response.statusCode = HttpStatus.notFound;
          response.write(encodeApi(apiError('not_found', 404).body));
        }
      } else if (path.startsWith('/api/v1') && store != null) {
        response.headers.contentType = ContentType.json;
        response.headers.set('Cache-Control', 'private, no-store');
        final authorization = request.headers.value(
          HttpHeaders.authorizationHeader,
        );
        final bearer = apiBearerToken(request);
        if (authorization != null && bearer == null) {
          response.statusCode = HttpStatus.unauthorized;
          response.write(encodeApi(apiError('unauthenticated', 401).body));
        } else if (request.method == 'POST' &&
            bearer == null &&
            request.headers.value('origin') !=
                Platform.environment['APP_ORIGIN']) {
          response.statusCode = HttpStatus.forbidden;
          response.write(encodeApi(apiError('invalid_origin', 403).body));
        } else {
          final user = bearer == null
              ? await store.currentUser(request)
              : await store.userForNativeToken(bearer);
          if (user == null) {
            response.statusCode = HttpStatus.unauthorized;
            response.write(encodeApi(apiError('unauthenticated', 401).body));
          } else {
            final outcome = await handleApi(
              request,
              store,
              user,
              sessionId: bearer == null
                  ? await store.currentSessionId(request)
                  : await store.sessionIdForNativeToken(bearer),
              allowNewAccounts: registrationEnabled && mail != null,
            );
            response.statusCode = outcome.status;
            if (outcome.body != null) response.write(encodeApi(outcome.body));
          }
        }
      } else if (path.startsWith('/api/partner-logos/') &&
          store != null &&
          request.method == 'GET') {
        final id = path.substring('/api/partner-logos/'.length);
        final logo = await store.partnerLogo(id);
        response.headers.set('Cache-Control', 'no-store');
        if (logo == null) {
          response.statusCode = HttpStatus.notFound;
        } else {
          response.headers.contentType = ContentType('image', 'webp');
          response.add(logo);
        }
      } else if (path == '/api/calendar' &&
          store != null &&
          request.method == 'GET') {
        final user = await store.currentUser(request);
        if (user == null) {
          response.statusCode = HttpStatus.unauthorized;
        } else {
          final events = await store.calendarEvents(user.id);
          response.headers.contentType = ContentType(
            'text',
            'calendar',
            charset: 'utf-8',
          );
          response.headers.set(
            'Content-Disposition',
            'attachment; filename="benconnect.ics"',
          );
          response.headers.set('Cache-Control', 'private, no-store');
          response.write(bookingCalendar(events, english));
        }
      } else if (request.method == 'POST' &&
          store != null &&
          {'/lehrer/apply', '/admin/teachers'}.contains(path)) {
        if (request.headers.value('origin') !=
            Platform.environment['APP_ORIGIN']) {
          response.statusCode = HttpStatus.forbidden;
        } else if (!allowAuthAttempt(
          authAttempts,
          request,
          path,
          path == '/lehrer/apply' ? 5 : 30,
        )) {
          response.statusCode = HttpStatus.tooManyRequests;
        } else {
          final user = await store.currentUser(request);
          if (user == null) {
            redirect(
              response,
              loginLocation(
                next: path == '/admin/teachers' ? '/admin/teachers' : '/lehrer',
              ),
            );
          } else {
            try {
              final fields = await formFields(request);
              if (path == '/admin/teachers') {
                if (!user.isAdmin) {
                  response.statusCode = HttpStatus.notFound;
                } else {
                  final decision = fields['decision'];
                  final saved =
                      (decision == 'approve' || decision == 'reject') &&
                      await store.reviewTeacherApplication(
                        user.id,
                        fields['id'] ?? '',
                        decision == 'approve',
                      );
                  redirect(
                    response,
                    '/admin/teachers?result=${saved ? 'saved' : 'unavailable'}',
                  );
                }
              } else {
                final result = await store.submitTeacherApplication(
                  user.id,
                  fields,
                );
                redirect(response, '/lehrer?result=$result');
              }
            } on FormatException {
              response.statusCode = HttpStatus.badRequest;
            } on HttpException {
              response.statusCode = HttpStatus.requestEntityTooLarge;
            }
          }
        }
      } else if (request.method == 'POST' &&
          store != null &&
          {
            '/dashboard/classrooms/create',
            '/dashboard/classrooms/content',
            '/dashboard/classrooms/teacher',
            '/dashboard/classrooms/student',
            '/dashboard/classrooms/feedback',
            '/dashboard/classrooms/settings',
            '/dashboard/classrooms/board',
          }.contains(path)) {
        if (request.headers.value('origin') !=
            Platform.environment['APP_ORIGIN']) {
          response.statusCode = HttpStatus.forbidden;
        } else if (!allowAuthAttempt(
          authAttempts,
          request,
          path,
          path == '/dashboard/classrooms/create' ? 5 : 30,
        )) {
          response.statusCode = HttpStatus.tooManyRequests;
        } else {
          final user = await store.currentUser(request);
          if (user == null) {
            redirect(response, loginLocation(next: '/dashboard/classrooms'));
          } else {
            Map<String, String> fields;
            try {
              // Die Homepage-Vorlage kann bis zu 20 Karten mit Text enthalten.
              fields = await formFields(
                request,
                maxBytes: path == '/dashboard/classrooms/board'
                    ? 256 * 1024
                    : 16 * 1024,
              );
            } on FormatException {
              response.statusCode = HttpStatus.badRequest;
              await response.close();
              continue;
            } on HttpException {
              response.statusCode = HttpStatus.requestEntityTooLarge;
              await response.close();
              continue;
            }
            if (path == '/dashboard/classrooms/create') {
              final result = await store.createClassroom(user.id, fields);
              redirect(
                response,
                result == 'invalid' ||
                        result == 'taken' ||
                        result == 'forbidden'
                    ? '/dashboard/classrooms?result=$result'
                    : '/dashboard/classrooms',
              );
            } else if (path == '/dashboard/classrooms/board') {
              final classroomId = fields['classroomId'] ?? '';
              final result = await store.saveClassroomBoard(
                user.id,
                classroomId,
                fields['layout'] ?? '',
              );
              redirect(
                response,
                Uri(
                  path: '/dashboard/classrooms/$classroomId',
                  queryParameters: {'result': result},
                ).toString(),
              );
            } else if (path == '/dashboard/classrooms/settings') {
              final classroomId = fields['classroomId'] ?? '';
              final result = await store.updateClassroom(user.id, fields);
              redirect(
                response,
                Uri(
                  path: '/dashboard/classrooms/$classroomId',
                  queryParameters: {'result': result},
                ).toString(),
              );
            } else if (path == '/dashboard/classrooms/feedback') {
              final classroomId = fields['classroomId'] ?? '';
              final assignmentId = fields['assignmentId'] ?? '';
              final result = await store.giveClassroomFeedback(
                user.id,
                classroomId,
                fields['submissionId'] ?? '',
                fields['feedback'] ?? '',
              );
              redirect(
                response,
                Uri(
                  path:
                      '/dashboard/classrooms/$classroomId/assignments/$assignmentId',
                  queryParameters: {'result': result},
                ).toString(),
              );
            } else {
              final classroomId = fields['classroomId'] ?? '';
              final result = path.endsWith('/content')
                  ? await store.createClassroomContent(user.id, fields)
                  : path.endsWith('/student')
                  ? await store.addClassroomStudent(user.id, fields)
                  : await store.addClassroomTeacher(user.id, fields);
              final target =
                  await store.managedClassroom(user.id, classroomId) == null
                  ? '/dashboard/classrooms'
                  : '/dashboard/classrooms/$classroomId';
              redirect(response, '$target?result=$result');
            }
          }
        }
      } else if (request.method == 'POST' &&
          store != null &&
          const {
            '/Tutor/apply',
            '/Tutor/resend',
            '/Tutor/consent',
            '/admin/tutors',
          }.contains(path)) {
        final origin = Platform.environment['APP_ORIGIN'];
        if (origin == null || request.headers.value('origin') != origin) {
          response.statusCode = HttpStatus.forbidden;
          response.write('Unzulässige Anfrage.');
        } else {
          final user = await store.currentUser(request);
          try {
            final fields = await formFields(request);
            final decision = fields['decision'];
            final validDecision =
                decision == 'approve' || decision == 'decline';
            if (path == '/Tutor/consent') {
              final recorded =
                  validDecision &&
                  await store.decideTutorGuardianConsent(
                    fields['token'] ?? '',
                    user?.id,
                    decision == 'approve',
                  );
              redirect(
                response,
                '/Tutor/consent?result=${recorded ? (decision == 'approve' ? 'approved' : 'declined') : 'invalid'}',
              );
            } else if (user == null) {
              redirect(
                response,
                loginLocation(next: path == '/admin/tutors' ? path : '/Tutor'),
              );
            } else if (path == '/admin/tutors') {
              if (!user.isAdmin) {
                response.statusCode = HttpStatus.notFound;
              } else {
                final saved =
                    validDecision &&
                    await store.reviewTutorApplication(
                      user.id,
                      fields['userId'] ?? '',
                      decision == 'approve',
                    );
                redirect(
                  response,
                  '/admin/tutors?result=${saved ? 'saved' : 'unavailable'}',
                );
              }
            } else {
              final result = path == '/Tutor/apply'
                  ? await store.submitTutorApplication(
                      user,
                      fields,
                      mail,
                      origin,
                    )
                  : await store.sendTutorGuardianConsent(user, mail, origin);
              redirect(response, '/Tutor?result=$result');
            }
          } on FormatException {
            response.statusCode = HttpStatus.badRequest;
          } on HttpException {
            response.statusCode = HttpStatus.requestEntityTooLarge;
          }
        }
      } else if (request.method == 'POST' &&
          store != null &&
          (path == '/login' ||
              path == '/logout' ||
              path.startsWith('/dashboard/groups/') ||
              path.startsWith('/dashboard/bookings/') ||
              path.startsWith('/dashboard/settings/') ||
              path == '/dashboard/schools/apply' ||
              path == '/provider/apply' ||
              path.startsWith('/provider/rooms/') ||
              path == '/register/start' ||
              path == '/register/verify' ||
              path == '/forgot-password' ||
              path == '/reset-password' ||
              path == '/dashboard/schools/manage' ||
              path == '/dashboard/schools/membership' ||
              path == '/dashboard/schools/classes/manage' ||
              path == '/admin/review' ||
              path == '/admin/manage' ||
              path == '/admin/partners/manage' ||
              path == '/admin/partners/logo')) {
        final origin = request.headers.value('origin');
        final expectedOrigin = Platform.environment['APP_ORIGIN'];
        if (origin == null ||
            expectedOrigin == null ||
            origin != expectedOrigin) {
          response.statusCode = HttpStatus.forbidden;
        } else if ((path == '/register/start' || path == '/forgot-password') &&
            !allowAuthAttempt(authAttempts, request, path, 5)) {
          response.statusCode = HttpStatus.tooManyRequests;
        } else if (path == '/admin/partners/logo') {
          final user = await store.currentUser(request);
          if (user == null) {
            redirect(response, '/login');
          } else if (!user.isAdmin) {
            response.statusCode = HttpStatus.notFound;
          } else {
            try {
              final upload = await parseLogoUpload(request);
              final result = upload.logo == null
                  ? 'logo'
                  : await store.savePartnerLogo(
                      user.id,
                      upload.id,
                      upload.logo!,
                    );
              redirect(response, '/admin/partners?result=$result');
            } on FormatException {
              redirect(response, '/admin/partners?result=logo');
            } on HttpException {
              redirect(response, '/admin/partners?result=logo');
            }
          }
        } else if (path == '/logout') {
          await store.signOut(request);
          redirect(response, loginLocation(status: 'signed-out'));
        } else if (path == '/register/start' &&
            registrationEnabled &&
            mail != null) {
          final fields = await formFields(request);
          final result = await store.beginRegistration(fields, english, mail);
          if (result == 'sent') {
            response.cookies.add(
              Cookie(
                  'benconnect_pending_email',
                  Uri.encodeComponent(
                    (fields['email'] ?? '').trim().toLowerCase(),
                  ),
                )
                ..path = '/register'
                ..httpOnly = true
                ..secure = expectedOrigin.startsWith('https://')
                ..sameSite = SameSite.lax
                ..maxAge = 300,
            );
          }
          redirect(response, '/register?result=$result');
        } else if (path == '/register/verify' &&
            registrationEnabled &&
            mail != null) {
          final fields = await formFields(request);
          final email = request.cookies
              .where((cookie) => cookie.name == 'benconnect_pending_email')
              .firstOrNull
              ?.value;
          fields['email'] = email == null ? '' : Uri.decodeComponent(email);
          final result = await store.finishRegistration(fields);
          if (result == 'verified') {
            response.cookies.add(
              Cookie('benconnect_pending_email', '')
                ..path = '/register'
                ..maxAge = 0
                ..httpOnly = true,
            );
          }
          redirect(
            response,
            result == 'verified' ? '/login' : '/register?result=invalid',
          );
        } else if (path == '/forgot-password' && mail != null) {
          final fields = await formFields(request);
          final result = await store.requestPasswordReset(
            fields['email'] ?? '',
            english,
            mail,
            expectedOrigin,
          );
          redirect(response, '/forgot-password?result=$result');
        } else if (path == '/reset-password') {
          final fields = await formFields(request);
          final result = await store.resetPassword(fields);
          redirect(
            response,
            result == 'saved' ? '/login' : '/forgot-password?result=invalid',
          );
        } else if (path == '/register/start' ||
            path == '/register/verify' ||
            path == '/forgot-password') {
          response.statusCode = HttpStatus.serviceUnavailable;
        } else if (path.startsWith('/dashboard/groups/') ||
            path.startsWith('/dashboard/bookings/') ||
            path.startsWith('/dashboard/settings/') ||
            path == '/dashboard/schools/apply' ||
            path == '/provider/apply' ||
            path.startsWith('/provider/rooms/') ||
            path == '/dashboard/schools/manage' ||
            path == '/dashboard/schools/membership' ||
            path == '/dashboard/schools/classes/manage' ||
            path == '/admin/review' ||
            path == '/admin/manage' ||
            path == '/admin/partners/manage') {
          final user = await store.currentUser(request);
          if (user == null) {
            redirect(response, '/login');
          } else {
            try {
              final fields = await formFields(request);
              String? newInviteToken;
              final result = switch (path) {
                '/dashboard/groups/invite' => await store.inviteToGroup(
                  user.id,
                  fields['id'] ?? '',
                  fields['inviteeId'] ?? '',
                ),
                '/dashboard/groups/invitation' =>
                  fields['intent'] == 'accept' || fields['intent'] == 'decline'
                      ? await store.respondToGroupInvitation(
                          user.id,
                          fields['invitationId'] ?? '',
                          fields['intent'] == 'accept',
                        )
                      : 'invalid',
                '/dashboard/groups/join' => await store.redeemGroupInviteLink(
                  user.id,
                  fields['token'] ?? '',
                ),
                '/dashboard/groups/invite-link' => await (() async {
                  newInviteToken = await store.createGroupInviteLink(
                    user.id,
                    fields['id'] ?? '',
                  );
                  return newInviteToken == null ? 'missing' : 'created';
                })(),
                '/dashboard/groups/invite-link/revoke' =>
                  await store.revokeGroupInviteLink(
                    user.id,
                    fields['linkId'] ?? '',
                  ),
                '/dashboard/groups/create' => await store.createGroup(
                  user.id,
                  fields,
                ),
                '/dashboard/groups/edit' => await store.editGroup(
                  user.id,
                  fields,
                ),
                '/dashboard/groups/delete' => await store.deleteGroup(
                  user.id,
                  fields['id'] ?? '',
                ),
                '/dashboard/groups/chat' => (await store.sendGroupMessage(
                  user,
                  fields['id'] ?? '',
                  fields['text'] ?? '',
                )).status,
                '/dashboard/groups/membership' =>
                  fields['intent'] == 'join' || fields['intent'] == 'leave'
                      ? await store.changeMembership(
                          user.id,
                          fields['id'] ?? '',
                          fields['intent'] == 'join',
                        )
                      : 'invalid',
                '/dashboard/bookings/create' => await store.reserveRoom(
                  user.id,
                  fields,
                  english ? 'en' : 'de',
                ),
                '/dashboard/bookings/cancel' => await store.cancelBooking(
                  user.id,
                  fields['id'] ?? '',
                ),
                '/dashboard/settings/name' => await store.changeDisplayName(
                  user.id,
                  fields['name'] ?? '',
                ),
                '/dashboard/settings/password' => await store.changePassword(
                  user.id,
                  await store.currentSessionId(request),
                  fields['current'] ?? '',
                  fields['next'] ?? '',
                ),
                '/dashboard/settings/anonymize' => await (() async {
                  final outcome = await store.anonymizeAccount(
                    user.id,
                    fields['password'] ?? '',
                  );
                  if (outcome == 'deleted') await store.signOut(request);
                  return outcome;
                })(),
                '/dashboard/settings/revoke' => await (() async {
                  final currentId = await store.currentSessionId(request);
                  if (currentId != null)
                    await store.revokeDevice(
                      user.id,
                      currentId,
                      fields['id'] ?? '',
                    );
                  return 'saved';
                })(),
                '/dashboard/schools/apply' =>
                  await store.submitSchoolApplication(user.id, fields),
                '/provider/apply' => await store.submitPartnerApplication(
                  user.id,
                  fields,
                ),
                '/provider/rooms/create' => await store.createRoom(
                  user,
                  fields,
                ),
                '/provider/rooms/rename' => await store.renameRoom(
                  user,
                  fields['id'] ?? '',
                  fields['name'] ?? '',
                ),
                '/provider/rooms/deactivate' => await store.deactivateRoom(
                  user,
                  fields['roomId'] ?? '',
                ),
                '/provider/rooms/availability' => await store.addAvailability(
                  user,
                  fields,
                ),
                '/dashboard/schools/manage' => await store.manageSchool(
                  user.id,
                  fields,
                ),
                '/dashboard/schools/membership' =>
                  fields['intent'] == 'join' || fields['intent'] == 'leave'
                      ? await store.changeSchoolGroupMembership(
                          user.id,
                          fields['schoolId'] ?? '',
                          fields['groupId'] ?? '',
                          fields['intent'] == 'join',
                        )
                      : 'invalid',
                '/dashboard/schools/classes/manage' => await store.manageClass(
                  user.id,
                  fields,
                  registrationEnabled && mail != null,
                ),
                '/admin/review' =>
                  user.isAdmin &&
                          {
                            'approveSchool',
                            'rejectSchool',
                            'approvePartner',
                            'rejectPartner',
                          }.contains(fields['intent'])
                      ? await store.reviewApplication(
                          user.id,
                          fields['id'] ?? '',
                          fields['intent']!.endsWith('School'),
                          fields['intent']!.startsWith('approve'),
                        )
                      : 'missing',
                '/admin/manage' =>
                  user.isAdmin
                      ? await store.administer(user.id, fields)
                      : 'missing',
                '/admin/partners/manage' =>
                  user.isAdmin
                      ? await store.managePartnerProfile(user.id, fields)
                      : 'missing',
                _ => 'invalid',
              };
              final schoolId = fields['schoolId'] ?? '';
              final target = path == '/admin/partners/manage'
                  ? '/admin/partners'
                  : path == '/admin/review' || path == '/admin/manage'
                  ? '/admin'
                  : path == '/dashboard/schools/classes/manage'
                  ? '/dashboard/schools/$schoolId/classes'
                  : path == '/dashboard/schools/manage' ||
                        path == '/dashboard/schools/membership'
                  ? '/dashboard/schools/$schoolId'
                  : path == '/dashboard/groups/invite' ||
                        path == '/dashboard/groups/invite-link/revoke'
                  ? '/dashboard/groups/invite'
                  : path == '/dashboard/groups/chat' && result != 'missing'
                  ? '/dashboard/groups/chat'
                  : path.startsWith('/dashboard/groups/')
                  ? '/dashboard/groups'
                  : path == '/dashboard/settings/anonymize' &&
                        result == 'deleted'
                  ? '/login'
                  : path.startsWith('/dashboard/settings/')
                  ? '/dashboard/settings'
                  : path == '/dashboard/schools/apply'
                  ? '/dashboard/schools/apply'
                  : path == '/provider/apply'
                  ? '/provider/apply'
                  : path.startsWith('/provider/rooms/')
                  ? '/provider'
                  : path == '/dashboard/bookings/create' && result != 'created'
                  ? '/dashboard/rooms'
                  : '/dashboard/bookings';
              final query = fields['q'] ?? '';
              if (newInviteToken != null) {
                // Der Klartext-Link erscheint nur in dieser Antwort und wird nicht weitergeleitet.
                final groupId = fields['id'] ?? '';
                final group = await store.managedPublicGroup(user.id, groupId);
                final links = await store.groupInviteLinks(user.id, groupId);
                final origin = Platform.environment['APP_ORIGIN'];
                final page = renderPage(
                  path,
                  english,
                  content,
                  bodyOverride: groupInvitePage(
                    id: groupId,
                    groupName: group == null ? '' : group['name'] as String,
                    candidates: const [],
                    links: links,
                    query: '',
                    en: english,
                    newLink:
                        '${origin ?? ''}/dashboard/groups/join/$newInviteToken',
                  ),
                  titleOverride: english
                      ? 'Invite members'
                      : 'Mitglieder einladen',
                  statusOverride: 200,
                  signedIn: true,
                );
                response.statusCode = page.status;
                response.headers.contentType = ContentType.html;
                response.headers.set('Cache-Control', 'private, no-store');
                response.write(page.html);
              } else
              redirect(
                response,
                Uri(
                  path: target,
                  queryParameters: {
                    'result': result,
                    if (path == '/dashboard/groups/chat' && result != 'missing')
                      'id': fields['id']!,
                    if ((path == '/dashboard/groups/invite' ||
                            path == '/dashboard/groups/invite-link/revoke') &&
                        validUuid(fields['id'] ?? ''))
                      'id': fields['id']!,
                    if (path == '/dashboard/groups/membership' &&
                        query.isNotEmpty &&
                        query.length <= 80)
                      'q': query,
                  },
                ).toString(),
              );
            } on FormatException {
              response.statusCode = HttpStatus.badRequest;
            } on HttpException {
              response.statusCode = HttpStatus.requestEntityTooLarge;
            }
          }
        } else {
          try {
            if (!allowAuthAttempt(authAttempts, request, '/login', 10)) {
              response.statusCode = HttpStatus.tooManyRequests;
              await response.close();
              continue;
            }
            final fields = await formFields(request);
            final email = fields['email'] ?? '';
            final password = fields['password'] ?? '';
            final next = safeLoginReturn(fields['next']);
            if (email.length > 254 ||
                password.length > 128 ||
                email.isEmpty ||
                password.isEmpty) {
              redirect(response, loginLocation(next: next, status: 'invalid'));
            } else {
              final user = await store.signIn(email, password, response);
              redirect(
                response,
                user == null
                    ? loginLocation(next: next, status: 'invalid')
                    : next ?? '/dashboard',
              );
            }
          } on FormatException {
            response.statusCode = HttpStatus.badRequest;
          } on HttpException {
            response.statusCode = HttpStatus.requestEntityTooLarge;
          }
        }
      } else if (request.method != 'GET' && request.method != 'HEAD') {
        response.statusCode = HttpStatus.methodNotAllowed;
        response.write('Method not allowed');
      } else {
        if (path == '/status') {
          final timer = Stopwatch()..start();
          var ready = false;
          if (store != null) {
            try {
              await store.rows('SELECT 1');
              ready = true;
            } catch (_) {
              ready = false;
            }
          }
          final body =
              '<div class="stack narrow"><h1>${english ? 'System status' : 'Systemstatus'}</h1>'
              '<p>${english ? 'Current database check' : 'Aktuelle Datenbankprüfung'}</p>'
              '<div class="card"><strong>PostgreSQL</strong><p>${ready ? (english ? 'Available' : 'Erreichbar') + ' · ${timer.elapsedMilliseconds} ms' : (english ? 'Unavailable' : 'Nicht erreichbar')}</p></div></div>';
          final page = renderPage(path, english, content, bodyOverride: body);
          response.statusCode = page.status;
          response.headers.contentType = ContentType.html;
          response.write(page.html);
          await response.close();
          continue;
        }
        if (request.uri.queryParameters.containsKey('lang')) {
          response.cookies.add(
            Cookie('language', english ? 'en' : 'de')
              ..path = '/'
              ..httpOnly = true
              ..sameSite = SameSite.lax,
          );
        }
        final user = store == null ? null : await store.currentUser(request);
        RenderedPage page;
        if (path == '/lehrer') {
          final schools = user == null || store == null
              ? <Map<String, dynamic>>[]
              : await store.teacherApplicationOptions(user.id);
          final applications = user == null || store == null
              ? <Map<String, dynamic>>[]
              : await store.teacherApplicationsForUser(user.id);
          final verified = user == null || store == null
              ? <Map<String, dynamic>>[]
              : await store.verifiedTeacherSchools(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: teacherApplicationPage(
              user?.name,
              schools,
              applications,
              verified,
              request.uri.queryParameters['result'],
            ),
            titleOverride: 'Lehrer werden',
            statusOverride: 200,
            signedIn: user != null,
          );
        } else if (path == '/admin/teachers' && user != null && store != null) {
          page = user.isAdmin
              ? renderPage(
                  path,
                  english,
                  content,
                  bodyOverride: teacherAdminPage(
                    await store.teacherApplicationsForReview(user.id),
                    request.uri.queryParameters['result'],
                  ),
                  titleOverride: 'Lehrkräfte-Bewerbungen',
                  statusOverride: 200,
                  signedIn: true,
                )
              : renderPage(
                  path,
                  english,
                  content,
                  statusOverride: 404,
                  signedIn: true,
                );
        } else if (path == '/Tutor' || path == '/tutor') {
          final status = user == null || store == null
              ? null
              : await store.tutorApplicationStatus(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: tutorApplicationPage(
              tutorAgreement,
              user,
              status,
              request.uri.queryParameters['result'],
            ),
            titleOverride: 'Als Tutor bewerben',
            statusOverride: 200,
            signedIn: user != null,
          );
        } else if (path == '/tutorenvereinbarung') {
          page = renderPage(
            path,
            english,
            content,
            bodyOverride:
                '<div class="stack"><p><a href="/Tutor">Als Tutor bewerben</a></p>$tutorAgreement</div>',
            titleOverride: 'Tutorenvereinbarung von BenConnect',
            statusOverride: 200,
            signedIn: user != null,
          );
        } else if (path == '/Tutor/consent' && store != null) {
          final token = request.uri.queryParameters['token'] ?? '';
          final applicant = await store.tutorGuardianApplicant(token, user?.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: tutorConsentPage(
              token,
              applicant,
              request.uri.queryParameters['result'],
            ),
            titleOverride: 'Elternentscheidung zur Tutorentätigkeit',
            statusOverride: 200,
            signedIn: user != null,
          );
        } else if (path == '/admin/tutors' && user != null && store != null) {
          page = user.isAdmin
              ? renderPage(
                  path,
                  english,
                  content,
                  bodyOverride: tutorAdminPage(
                    await store.tutorApplicationsForReview(user.id),
                    request.uri.queryParameters['result'],
                  ),
                  titleOverride: 'Tutorbewerbungen',
                  statusOverride: 200,
                  signedIn: true,
                )
              : renderPage(
                  path,
                  english,
                  content,
                  statusOverride: 404,
                  signedIn: true,
                );
        } else if (path == '/login' && store != null) {
          final next = safeLoginReturn(request.uri.queryParameters['next']);
          if (user != null) {
            redirect(response, next ?? '/dashboard');
            await response.close();
            continue;
          }
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: loginPage(
              english,
              next: next,
              invalid:
                  request.uri.queryParameters['status'] == 'invalid' ||
                  request.uri.queryParameters.containsKey('error'),
              signedOut: request.uri.queryParameters['status'] == 'signed-out',
            ),
            titleOverride: english ? 'Sign in' : 'Anmelden',
            statusOverride: 200,
          );
        } else if (path == '/logout' && store != null) {
          if (user == null) {
            redirect(response, loginLocation(status: 'signed-out'));
            await response.close();
            continue;
          }
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: logoutPage(english),
            titleOverride: english ? 'Sign out' : 'Abmelden',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/register' && store != null && mail != null) {
          if (request.uri.queryParameters.containsKey('reset')) {
            response.cookies.add(
              Cookie('benconnect_pending_email', '')
                ..path = '/register'
                ..maxAge = 0
                ..httpOnly = true,
            );
          }
          final pending = request.uri.queryParameters.containsKey('reset')
              ? null
              : request.cookies
                    .where(
                      (cookie) => cookie.name == 'benconnect_pending_email',
                    )
                    .firstOrNull
                    ?.value;
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: registerPage(
              english,
              enabled: registrationEnabled,
              pendingEmail: pending == null
                  ? null
                  : Uri.decodeComponent(pending),
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: english ? 'Create an account' : 'Konto erstellen',
            statusOverride: 200,
          );
        } else if (path == '/forgot-password' &&
            store != null &&
            mail != null) {
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: forgotPasswordPage(
              english,
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: english
                ? 'Reset your password'
                : 'Passwort zurücksetzen',
            statusOverride: 200,
          );
        } else if (path == '/reset-password' && store != null) {
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: resetPasswordPage(
              english,
              request.uri.queryParameters['email'],
              request.uri.queryParameters['token'],
            ),
            titleOverride: english
                ? 'Set a new password'
                : 'Neues Passwort festlegen',
            statusOverride: 200,
          );
        } else if (path == '/dashboard' && user != null && store != null) {
          final groups = await store.dashboardGroups(user.id);
          final bookings = await store.upcomingBookings(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: dashboardPage(user, groups, bookings, english),
            titleOverride: 'Dashboard',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/dashboard/groups/chat' &&
            user != null &&
            store != null) {
          final id = request.uri.queryParameters['id'] ?? '';
          final cursor = request.uri.queryParameters['before'];
          final chat = await store.groupChat(
            user.id,
            id,
            cursor != null && validUuid(cursor) ? cursor : null,
          );
          final title = english ? 'Group chat' : 'Gruppenchat';
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: chat == null
                ? '<div class="stack"><h1>$title</h1><p>${english ? 'This chat is unavailable.' : 'Dieser Chat ist nicht verfügbar.'}</p></div>'
                : groupChatPage(
                    id,
                    chat.name,
                    chat.schoolId,
                    chat.messages,
                    chat.nextBefore,
                    english,
                    older: cursor != null,
                    invalid: request.uri.queryParameters['result'] == 'invalid',
                  ),
            titleOverride: title,
            statusOverride: chat == null ? 404 : 200,
            signedIn: true,
          );
        } else if (path == '/dashboard/groups' &&
            user != null &&
            store != null) {
          final query = (request.uri.queryParameters['q'] ?? '').trim();
          final groups = await store.groups(
            user.id,
            query.length > 80 ? query.substring(0, 80) : query,
          );
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: groupsPage(
              groups,
              query,
              english,
              result: request.uri.queryParameters['result'],
              invitations: await store.groupInvitations(user.id),
            ),
            titleOverride: english ? 'Study groups' : 'Lerngruppen',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/dashboard/groups/invite' &&
            user != null &&
            store != null) {
          final id = request.uri.queryParameters['id'] ?? '';
          final group = await store.managedPublicGroup(user.id, id);
          final title = english ? 'Invite members' : 'Mitglieder einladen';
          if (group == null) {
            page = renderPage(
              path,
              english,
              content,
              bodyOverride:
                  '<div class="stack"><h1>$title</h1><p>${english ? 'This study group is unavailable.' : 'Die Lerngruppe ist nicht verfügbar.'}</p></div>',
              titleOverride: title,
              statusOverride: 404,
              signedIn: true,
            );
          } else {
            final rawQuery = (request.uri.queryParameters['q'] ?? '').trim();
            final query = rawQuery.length > 80
                ? rawQuery.substring(0, 80)
                : rawQuery;
            final candidates = query.length >= 3
                ? await store.groupInviteCandidates(user.id, id, query)
                : <Map<String, dynamic>>[];
            page = renderPage(
              path,
              english,
              content,
              bodyOverride: groupInvitePage(
                id: id,
                groupName: group['name'] as String,
                candidates: candidates,
                links: await store.groupInviteLinks(user.id, id),
                query: query,
                en: english,
                result: request.uri.queryParameters['result'],
              ),
              titleOverride: title,
              statusOverride: 200,
              signedIn: true,
            );
          }
        } else if (path.startsWith('/dashboard/groups/join/') &&
            user != null &&
            store != null) {
          final token = path.substring('/dashboard/groups/join/'.length);
          final preview = await store.groupInviteLinkPreview(user.id, token);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: groupJoinPage(token, preview, english),
            titleOverride: english
                ? 'Study group invitation'
                : 'Einladung zur Lerngruppe',
            statusOverride: preview == null ? 404 : 200,
            signedIn: true,
          );
        } else if (path == '/dashboard/rooms' &&
            user != null &&
            store != null) {
          final query = (request.uri.queryParameters['q'] ?? '').trim();
          final rooms = await store.rooms(
            query.length > 80 ? query.substring(0, 80) : query,
          );
          final windows = <String, List<Map<String, dynamic>>>{};
          final options = <String, List<Map<String, dynamic>>>{};
          for (final room in rooms) {
            windows[room['id'] as String] = await store.windows(
              room['id'] as String,
            );
            options[room['id'] as String] = await store.bookingOptions(
              room['id'] as String,
            );
          }
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: roomsPage(
              rooms,
              windows,
              options,
              query,
              english,
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: english ? 'Study rooms' : 'Lernräume',
            statusOverride: 200,
            signedIn: true,
          );
        } else if ((path == '/dashboard/bookings' ||
                path == '/dashboard/calendar') &&
            user != null &&
            store != null) {
          final calendar = path == '/dashboard/calendar';
          final bookings = await store.bookings(user.id, calendar: calendar);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: bookingsPage(
              bookings,
              calendar,
              english,
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: calendar
                ? (english ? 'Calendar' : 'Kalender')
                : (english ? 'My bookings' : 'Meine Buchungen'),
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/dashboard/settings/export' &&
            request.method == 'GET' &&
            user != null &&
            store != null) {
          final export = await store.exportUserData(user.id);
          final json = JsonEncoder.withIndent(
            '  ',
            (value) => value is DateTime
                ? value.toUtc().toIso8601String()
                : value.toString(),
          ).convert(export);
          response.statusCode = HttpStatus.ok;
          response.headers.contentType = ContentType(
            'application',
            'json',
            charset: 'utf-8',
          );
          response.headers.set(
            'Content-Disposition',
            'attachment; filename="benconnect-datenexport.json"',
          );
          response.headers.set('Cache-Control', 'private, no-store');
          response.write(json);
          await response.close();
          continue;
        } else if (path == '/dashboard/settings' &&
            user != null &&
            store != null) {
          final currentId = await store.currentSessionId(request);
          final sessions = await store.sessions(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: settingsPage(
              user,
              currentId,
              sessions,
              english,
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: english ? 'Settings' : 'Einstellungen',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/dashboard/schools' &&
            user != null &&
            store != null) {
          final schools = await store.schoolMemberships(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: schoolsPage(schools, english),
            titleOverride: english ? 'My schools' : 'Meine Schulen',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/dashboard/classrooms' &&
            user != null &&
            store != null) {
          final schools = await store.classroomSchools(user.id);
          final classrooms = await store.myClassrooms(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: classroomDashboardPage(
              schools,
              classrooms,
              request.uri.queryParameters['result'],
            ),
            titleOverride: 'Meine Klassenhomepages',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path.startsWith('/dashboard/classrooms/') &&
            path.split('/').length == 6 &&
            path.split('/')[4] == 'assignments' &&
            user != null &&
            store != null) {
          final classroomId = path.split('/')[3];
          final assignmentId = path.split('/')[5];
          final classroom = await store.managedClassroom(user.id, classroomId);
          final assignment = classroom == null
              ? null
              : await store.classroomAssignment(
                  classroomId,
                  assignmentId,
                  user.id,
                );
          if (classroom == null ||
              assignment == null ||
              !{'OWNER', 'ADMIN', 'TEACHER'}.contains(classroom['role'])) {
            page = renderPage(
              path,
              english,
              content,
              statusOverride: 404,
              signedIn: true,
            );
          } else {
            final submissions = await store.classroomSubmissionsForTeacher(
              user.id,
              classroomId,
              assignmentId,
            );
            final files = <String, List<Map<String, dynamic>>>{};
            for (final submission in submissions) {
              final id = submission['id'] as String;
              files[id] = await store.classroomSubmissionFiles(id);
            }
            page = renderPage(
              path,
              english,
              content,
              bodyOverride: classroomSubmissionsPage(
                classroom,
                assignment,
                submissions,
                request.uri.queryParameters['result'],
                files,
              ),
              titleOverride: 'Hausaufgabenabgaben',
              statusOverride: 200,
              signedIn: true,
            );
          }
        } else if (path.startsWith('/dashboard/classrooms/') &&
            path.split('/').length == 4 &&
            user != null &&
            store != null) {
          final classroomId = path.split('/').last;
          final classroom = await store.managedClassroom(user.id, classroomId);
          if (classroom == null ||
              !{'OWNER', 'ADMIN', 'TEACHER'}.contains(classroom['role'])) {
            page = renderPage(
              path,
              english,
              content,
              statusOverride: 404,
              signedIn: true,
            );
          } else {
            final announcements = await store.classroomContent(
              classroomId,
              'announcements',
            );
            final assignments = await store.classroomContent(
              classroomId,
              'assignments',
            );
            final teachers = await store.classroomTeachers(
              user.id,
              classroomId,
            );
            final students = await store.classroomStudents(
              user.id,
              classroomId,
            );
            page = renderPage(
              path,
              english,
              content,
              bodyOverride: classroomManagePage(
                classroom,
                announcements,
                assignments,
                teachers,
                students,
                request.uri.queryParameters['result'],
              ),
              titleOverride: classroom['name'] as String,
              statusOverride: 200,
              signedIn: true,
            );
          }
        } else if (path == '/dashboard/schools/apply' &&
            user != null &&
            store != null) {
          final application = await store.schoolApplication(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: schoolApplicationPage(
              application,
              english,
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: english
                ? 'Apply for a school workspace'
                : 'Schule beantragen',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path.startsWith('/dashboard/schools/') &&
            path.split('/').length == 4 &&
            user != null &&
            store != null) {
          final schoolId = path.split('/').last;
          final school = await store.schoolDetail(user.id, schoolId);
          if (school == null) {
            page = renderPage(
              path,
              english,
              content,
              statusOverride: 404,
              signedIn: true,
            );
          } else {
            final groups = await store.schoolGroups(user.id, schoolId);
            final members = school['role'] == 'ADMIN'
                ? await store.schoolMembers(user.id, schoolId)
                : <Map<String, dynamic>>[];
            page = renderPage(
              path,
              english,
              content,
              bodyOverride: schoolDetailPage(
                school,
                groups,
                members,
                english,
                result: request.uri.queryParameters['result'],
              ),
              titleOverride: school['name'] as String,
              statusOverride: 200,
              signedIn: true,
            );
          }
        } else if (path.startsWith('/dashboard/schools/') &&
            path.endsWith('/classes') &&
            path.split('/').length == 5 &&
            user != null &&
            store != null) {
          final schoolId = path.split('/')[3];
          final school = await store.schoolDetail(user.id, schoolId);
          if (school == null) {
            page = renderPage(
              path,
              english,
              content,
              statusOverride: 404,
              signedIn: true,
            );
          } else {
            final classes = await store.schoolClasses(
              user.id,
              schoolId,
              school['role'] as String,
            );
            final roster = await store.schoolClassRoster(user.id, schoolId);
            final teachers = school['role'] == 'ADMIN'
                ? await store.schoolTeachers(user.id, schoolId)
                : <Map<String, dynamic>>[];
            page = renderPage(
              path,
              english,
              content,
              bodyOverride: classesPage(
                school,
                user.id,
                classes,
                roster,
                teachers,
                english,
                registrationEnabled && mail != null,
                result: request.uri.queryParameters['result'],
              ),
              titleOverride: english ? 'Classes' : 'Klassen',
              statusOverride: 200,
              signedIn: true,
            );
          }
        } else if (path == '/provider/apply' && user != null && store != null) {
          final application = await store.partnerApplication(user.id);
          final membership = await store.hasProviderMembership(user.id);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: partnerApplicationPage(
              application,
              membership,
              english,
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: english
                ? 'Become a room provider'
                : 'Raumpartner werden',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/provider' && user != null && store != null) {
          final providers = await store.providers(user);
          final rooms = <String, List<Map<String, dynamic>>>{};
          final windows = <String, List<Map<String, dynamic>>>{};
          for (final provider in providers) {
            final providerId = provider['id'] as String;
            rooms[providerId] = await store.providerRooms(user, providerId);
            for (final room in rooms[providerId]!) {
              windows[room['id'] as String] = await store.windows(
                room['id'] as String,
              );
            }
          }
          final number = request.uri.queryParameters['number'];
          final booking = number == null
              ? null
              : await store.providerBooking(user, number);
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: providerPage(
              providers,
              rooms,
              windows,
              booking,
              number,
              english,
              result: request.uri.queryParameters['result'],
            ),
            titleOverride: english
                ? 'Room provider portal'
                : 'Raumpartnerportal',
            statusOverride: 200,
            signedIn: true,
          );
        } else if (path == '/partners' && store != null) {
          final profiles = await store.partnerProfiles();
          final language =
              content[english ? 'en' : 'de'] as Map<String, dynamic>;
          final info =
              (language['pages'] as Map<String, dynamic>)['partners']
                  as List<dynamic>;
          page = renderPage(
            path,
            english,
            content,
            bodyOverride:
                publicBody(
                  'partners',
                  english,
                  content,
                  info[0] as String,
                  info[1] as String,
                ) +
                partnerProfiles(profiles, english),
            signedIn: user != null,
          );
        } else if (path == '/admin' && user != null && store != null) {
          if (!user.isAdmin) {
            page = renderPage(
              path,
              english,
              content,
              statusOverride: 404,
              signedIn: true,
            );
          } else {
            final schoolApps = await store.pendingSchoolApplications();
            final partnerApps = await store.pendingPartnerApplications();
            final users = await store.adminUsers();
            final groups = await store.adminGroups();
            final providers = await store.adminProviders();
            final rooms = await store.adminRooms();
            final schools = await store.adminSchools();
            final bookings = await store.adminBookings();
            page = renderPage(
              path,
              english,
              content,
              bodyOverride: adminPage(
                schoolApps,
                partnerApps,
                adminId: user.id,
                users: users,
                groups: groups,
                providers: providers,
                rooms: rooms,
                allSchools: schools,
                bookings: bookings,
                result: request.uri.queryParameters['result'],
              ),
              titleOverride: 'Verwaltung',
              statusOverride: 200,
              signedIn: true,
            );
          }
        } else if (path == '/admin/partners' &&
            user != null &&
            user.isAdmin &&
            store != null) {
          final profiles = await store.adminPartnerProfiles();
          page = renderPage(
            path,
            english,
            content,
            bodyOverride: adminPartnerProfilesPage(
              profiles,
              request.uri.queryParameters['result'],
            ),
            titleOverride: 'Partnerprofile',
            statusOverride: 200,
            signedIn: true,
          );
        } else if ((path.startsWith('/dashboard') ||
                path == '/provider' ||
                path.startsWith('/provider/') ||
                path == '/admin' ||
                path.startsWith('/admin/')) &&
            store != null &&
            user == null) {
          redirect(response, loginLocation(next: request.uri.toString()));
          await response.close();
          continue;
        } else {
          page = renderPage(path, english, content, signedIn: user != null);
        }
        response.statusCode = page.status;
        response.headers.contentType = ContentType.html;
        response.write(page.html);
      }
      await response.close();
    } catch (error) {
      stderr.writeln('BenConnect request failed: ${error.runtimeType}');
      try {
        response.statusCode = HttpStatus.serviceUnavailable;
        response.headers.contentType = ContentType.text;
        response.write('Service unavailable');
        await response.close();
      } catch (_) {
        // The connection may already have closed.
      }
    }
  }
}
