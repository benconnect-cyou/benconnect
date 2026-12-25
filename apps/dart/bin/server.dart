import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../lib/data.dart';
import '../lib/calendar.dart';
import '../lib/api.dart';
import '../lib/mail.dart';
import '../lib/logo.dart';
import '../lib/site.dart';
import '../lib/views.dart';

bool englishRequest(HttpRequest request) => request.uri.queryParameters['lang'] == 'en' ||
    (request.uri.queryParameters['lang'] != 'de' &&
        request.cookies.any((cookie) => cookie.name == 'language' && cookie.value == 'en'));

bool allowAuthAttempt(Map<String, List<DateTime>> attempts, HttpRequest request,
    String action, int limit) {
  final now = DateTime.now();
  attempts.removeWhere((_, times) {
    times.removeWhere((time) => now.difference(time) > const Duration(minutes: 1));
    return times.isEmpty;
  });
  final client = request.headers.value('x-benconnect-client-ip') ??
      request.connectionInfo?.remoteAddress.address ?? 'unknown';
  final key = '$action:$client';
  final times = attempts.putIfAbsent(key, () => []);
  if (times.length >= limit) return false;
  times.add(now);
  return true;
}

Future<Map<String, String>> formFields(HttpRequest request) async {
  if (request.headers.contentType?.mimeType != 'application/x-www-form-urlencoded') {
    throw const FormatException('Unsupported form encoding');
  }
  final body = BytesBuilder(copy: false);
  await for (final chunk in request) {
    body.add(chunk);
    if (body.length > 16 * 1024) throw const HttpException('Form too large');
  }
  return Uri.splitQueryString(utf8.decode(body.takeBytes()));
}

void redirect(HttpResponse response, String location) {
  response.statusCode = HttpStatus.seeOther;
  response.headers.set(HttpHeaders.locationHeader, location);
}

String? safeLoginReturn(String? value) {
  if (value == null || value.length > 512 || !value.startsWith('/') ||
      value.startsWith('//') || value.contains('\\') || value.contains('#') ||
      value.codeUnits.any((unit) => unit < 32 || unit == 127)) return null;
  final uri = Uri.tryParse(value);
  if (uri == null || uri.hasAuthority || uri.scheme.isNotEmpty ||
      uri.path.contains('\\')) return null;
  final path = uri.path;
  if (path == '/dashboard' || path.startsWith('/dashboard/') ||
      path == '/provider' || path.startsWith('/provider/') ||
      path == '/admin' || path.startsWith('/admin/')) return uri.toString();
  return null;
}

String loginLocation({String? next, String? status}) {
  final destination = safeLoginReturn(next);
  return Uri(path: '/login', queryParameters: {
    if (destination != null) 'next': destination,
    if (status != null) 'status': status,
  }).toString();
}

String? apiBearerToken(HttpRequest request) =>
  RegExp(r'^Bearer ([A-Za-z0-9_-]{43})$', caseSensitive: false)
    .firstMatch(request.headers.value(HttpHeaders.authorizationHeader) ?? '')?.group(1);

Future<void> main(List<String> args) async {
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final host = Platform.environment['HOST'] ?? '127.0.0.1';
  final content = jsonDecode(await File('web/content.json').readAsString()) as Map<String, dynamic>;
  content['legal'] = {
    for (final name in ['imprint', 'privacy', 'terms'])
      name: await File('web/legal/de/$name.txt').readAsString(),
  };
  final stylesheet = await File('web/style.css').readAsString();
  final databaseUrl = Platform.environment['DATABASE_URL'];
  final authSecret = Platform.environment['BETTER_AUTH_SECRET'];
  final store = databaseUrl != null && authSecret != null && authSecret.length >= 32
      ? DataStore(databaseUrl, authSecret) : null;
  final mail = MailService.fromEnvironment();
  final registrationEnabled = Platform.environment['ENABLE_REGISTRATION'] == 'true' &&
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
    response.headers.set('Referrer-Policy', 'strict-origin-when-cross-origin');
    response.headers.set('Cache-Control', 'private, no-store');
    if (path == '/health') {
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode({'status': 'ok', 'runtime': 'dart', 'databaseConfigured': store != null}));
    } else if (path == '/api/health' || path == '/api/metrics') {
      final start = DateTime.now();
      var ready = false;
      if (store != null) {
        try {
          await store.rows('SELECT 1').timeout(const Duration(seconds: 5));
          ready = true;
        } catch (_) { /* Readiness is false. */ }
      }
      final latency = ready ? DateTime.now().difference(start).inMilliseconds : null;
      if (path == '/api/health') {
        response.statusCode = ready ? 200 : 503;
        response.headers.contentType = ContentType.json;
        response.write(jsonEncode({'ready': ready, 'latencyMs': latency}));
      } else {
        response.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
        response.headers.set('Content-Type', 'text/plain; version=0.0.4; charset=utf-8');
        response.write('# HELP benconnect_database_ready PostgreSQL connection and query succeeded\n'
          '# TYPE benconnect_database_ready gauge\n'
          'benconnect_database_ready ${ready ? 1 : 0}\n'
          '${latency == null ? '' : '# TYPE benconnect_database_probe_duration_seconds gauge\nbenconnect_database_probe_duration_seconds ${latency / 1000}\n'}');
      }
    } else if (path == '/style.css') {
      response.headers.contentType = ContentType('text', 'css', charset: 'utf-8');
      response.write(stylesheet);
    } else if (path == '/robots.txt') {
      response.headers.contentType = ContentType.text;
      response.write('User-agent: *\nAllow: /\nDisallow: /dashboard\nDisallow: /provider\nDisallow: /api\nDisallow: /reset-password\nSitemap: https://benconnect.cyou/sitemap.xml\n');
    } else if (path == '/sitemap.xml') {
      final pages = ((content['de'] as Map<String, dynamic>)['pages'] as Map<String, dynamic>).keys
        .where((page) => !{'login', 'register', 'forgot-password', 'reset-password'}.contains(page));
      response.headers.contentType = ContentType('application', 'xml', charset: 'utf-8');
      response.write('<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
        '<url><loc>https://benconnect.cyou/</loc></url>${pages.map((page) => '<url><loc>https://benconnect.cyou/$page</loc></url>').join()}</urlset>');
    } else if (path == '/api/v1/content' && request.method == 'GET') {
      response.headers.contentType = ContentType.json;
      response.write(encodeApi(content[english ? 'en' : 'de']));
    } else if (path == '/api/v1/partners' && request.method == 'GET' && store != null) {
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
          try { payload = await boundedJson(request, 4096); } catch (_) { payload = null; }
          final fields = apiFields(payload);
          if (fields == null || fields.length != 2 || fields['email'] == null ||
              fields['password'] == null || fields['email']!.length > 254 ||
              fields['password']!.length > 128) {
            response.statusCode = HttpStatus.unprocessableEntity;
            response.write(encodeApi(apiError('invalid_credentials', 422).body));
          } else {
            final session = await store.createAppSession(fields['email']!, fields['password']!,
              userAgent: request.headers.value(HttpHeaders.userAgentHeader), native: true);
            if (session == null) {
              response.statusCode = HttpStatus.unauthorized;
              response.write(encodeApi(apiError('invalid_credentials', 401).body));
            } else {
              response.write(encodeApi({'accessToken': session.token, 'tokenType': 'Bearer',
                'expiresIn': 604800, 'user': {'id': session.user.id,
                  'name': session.user.name, 'email': session.user.email,
                  'isAdmin': session.user.isAdmin}}));
            }
          }
        }
      } else if (path == '/api/v1/native/auth/me' && request.method == 'GET') {
        final user = bearer == null ? null : await store.userForNativeToken(bearer);
        if (user == null) {
          response.statusCode = HttpStatus.unauthorized;
          response.write(encodeApi(apiError('unauthenticated', 401).body));
        } else {
          response.write(encodeApi({'user': {'id': user.id, 'name': user.name,
            'email': user.email, 'isAdmin': user.isAdmin}}));
        }
      } else if (path == '/api/v1/native/auth/revoke' && request.method == 'POST') {
        final user = bearer == null ? null : await store.userForNativeToken(bearer);
        if (user == null) {
          response.statusCode = HttpStatus.unauthorized;
          response.write(encodeApi(apiError('unauthenticated', 401).body));
        } else {
          await store.revokeNativeToken(bearer!);
          response.statusCode = HttpStatus.noContent;
        }
      } else if (request.method == 'POST' &&
          {'/api/v1/native/auth/register/start', '/api/v1/native/auth/register/verify',
           '/api/v1/native/auth/password/forgot', '/api/v1/native/auth/password/reset'}.contains(path)) {
        final sendMail = path.endsWith('/start') || path.endsWith('/forgot');
        if (sendMail && (!allowAuthAttempt(authAttempts, request, path, 5) || mail == null ||
            path.endsWith('/start') && !registrationEnabled)) {
          response.statusCode = mail == null || path.endsWith('/start') && !registrationEnabled
            ? HttpStatus.serviceUnavailable : HttpStatus.tooManyRequests;
          response.write(encodeApi(apiError(response.statusCode == 429 ? 'rate_limited' : 'unavailable',
            response.statusCode).body));
        } else {
          Object? payload;
          try { payload = await boundedJson(request, 4096); } catch (_) { payload = null; }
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
                await store.requestPasswordReset(fields['email'] ?? '', english, mail!,
                  Platform.environment['APP_ORIGIN'] ?? ''),
              _ => await store.resetPassword(fields),
            };
            response.statusCode = result == 'invalid' ? HttpStatus.unprocessableEntity : 200;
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
      if (request.method == 'POST' && request.headers.value('origin') != Platform.environment['APP_ORIGIN']) {
        response.statusCode = HttpStatus.forbidden;
        response.write(encodeApi(apiError('invalid_origin', 403).body));
      } else if (path == '/api/v1/auth/session' && request.method == 'GET') {
        final user = await store.currentUser(request);
        if (user == null) {
          response.statusCode = HttpStatus.unauthorized;
          response.write(encodeApi(apiError('unauthenticated', 401).body));
        } else {
          response.write(encodeApi({'user': {
            'id': user.id, 'name': user.name, 'email': user.email,
            'emailVerified': true, 'isAdmin': user.isAdmin,
          }}));
        }
      } else if (path == '/api/v1/auth/sign-in' && request.method == 'POST') {
        if (!allowAuthAttempt(authAttempts, request, 'api-sign-in', 10)) {
          response.statusCode = HttpStatus.tooManyRequests;
          response.write(encodeApi(apiError('rate_limited', 429).body));
        } else {
          Object? payload;
          try { payload = await boundedJson(request, 4096); }
          catch (_) { payload = null; }
          if (payload is! Map<String, dynamic> || payload.length != 2 ||
              payload['email'] is! String || payload['password'] is! String ||
              (payload['email'] as String).length > 254 ||
              (payload['password'] as String).length > 128) {
            response.statusCode = HttpStatus.unprocessableEntity;
            response.write(encodeApi(apiError('invalid_credentials', 422).body));
          } else {
            final user = await store.signIn(payload['email'] as String,
                payload['password'] as String, response);
            if (user == null) {
              response.statusCode = HttpStatus.unauthorized;
              response.write(encodeApi(apiError('invalid_credentials', 401).body));
            } else {
              response.write(encodeApi({'user': {
                'id': user.id, 'name': user.name, 'email': user.email,
                'emailVerified': true, 'isAdmin': user.isAdmin,
              }}));
            }
          }
        }
      } else if (path == '/api/v1/auth/sign-out' && request.method == 'POST') {
        await store.signOut(request);
        response.statusCode = HttpStatus.noContent;
      } else {
        response.statusCode = HttpStatus.notFound;
        response.write(encodeApi(apiError('not_found', 404).body));
      }
    } else if (path.startsWith('/api/v1') && store != null) {
      response.headers.contentType = ContentType.json;
      response.headers.set('Cache-Control', 'private, no-store');
      final authorization = request.headers.value(HttpHeaders.authorizationHeader);
      final bearer = apiBearerToken(request);
      if (authorization != null && bearer == null) {
        response.statusCode = HttpStatus.unauthorized;
        response.write(encodeApi(apiError('unauthenticated', 401).body));
      } else if (request.method == 'POST' && bearer == null &&
          request.headers.value('origin') != Platform.environment['APP_ORIGIN']) {
        response.statusCode = HttpStatus.forbidden;
        response.write(encodeApi(apiError('invalid_origin', 403).body));
      } else {
        final user = bearer == null ? await store.currentUser(request) : await store.userForNativeToken(bearer);
        if (user == null) {
          response.statusCode = HttpStatus.unauthorized;
          response.write(encodeApi(apiError('unauthenticated', 401).body));
        } else {
          final outcome = await handleApi(request, store, user,
            sessionId: bearer == null ? await store.currentSessionId(request) :
              await store.sessionIdForNativeToken(bearer),
            allowNewAccounts: registrationEnabled && mail != null);
          response.statusCode = outcome.status;
          if (outcome.body != null) response.write(encodeApi(outcome.body));
        }
      }
    } else if (path.startsWith('/api/partner-logos/') && store != null && request.method == 'GET') {
      final id = path.substring('/api/partner-logos/'.length);
      final logo = await store.partnerLogo(id);
      response.headers.set('Cache-Control', 'no-store');
      if (logo == null) {
        response.statusCode = HttpStatus.notFound;
      } else {
        response.headers.contentType = ContentType('image', 'webp');
        response.add(logo);
      }
    } else if (path == '/api/calendar' && store != null && request.method == 'GET') {
      final user = await store.currentUser(request);
      if (user == null) {
        response.statusCode = HttpStatus.unauthorized;
      } else {
        final events = await store.calendarEvents(user.id);
        response.headers.contentType = ContentType('text', 'calendar', charset: 'utf-8');
        response.headers.set('Content-Disposition', 'attachment; filename="benconnect.ics"');
        response.headers.set('Cache-Control', 'private, no-store');
        response.write(bookingCalendar(events, english));
      }
    } else if (request.method == 'POST' && store != null &&
        (path == '/login' || path == '/logout' || path.startsWith('/dashboard/groups/') ||
          path.startsWith('/dashboard/bookings/') || path.startsWith('/dashboard/settings/') ||
          path == '/dashboard/schools/apply' || path == '/provider/apply' ||
          path.startsWith('/provider/rooms/') || path == '/register/start' ||
          path == '/register/verify' || path == '/forgot-password' || path == '/reset-password' ||
          path == '/dashboard/schools/manage' || path == '/dashboard/schools/membership' ||
          path == '/dashboard/schools/classes/manage' || path == '/admin/review' ||
          path == '/admin/manage' || path == '/admin/partners/manage' ||
          path == '/admin/partners/logo')) {
      final origin = request.headers.value('origin');
      final expectedOrigin = Platform.environment['APP_ORIGIN'];
      if (origin == null || expectedOrigin == null || origin != expectedOrigin) {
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
            final result = upload.logo == null ? 'logo' :
              await store.savePartnerLogo(user.id, upload.id, upload.logo!);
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
      } else if (path == '/register/start' && registrationEnabled && mail != null) {
        final fields = await formFields(request);
        final result = await store.beginRegistration(fields, english, mail);
        if (result == 'sent') {
          response.cookies.add(Cookie('benconnect_pending_email', Uri.encodeComponent((fields['email'] ?? '').trim().toLowerCase()))
            ..path = '/register'
            ..httpOnly = true
            ..secure = expectedOrigin.startsWith('https://')
            ..sameSite = SameSite.lax
            ..maxAge = 300);
        }
        redirect(response, '/register?result=$result');
      } else if (path == '/register/verify' && registrationEnabled && mail != null) {
        final fields = await formFields(request);
        final email = request.cookies.where((cookie) => cookie.name == 'benconnect_pending_email').firstOrNull?.value;
        fields['email'] = email == null ? '' : Uri.decodeComponent(email);
        final result = await store.finishRegistration(fields);
        if (result == 'verified') {
          response.cookies.add(Cookie('benconnect_pending_email', '')
            ..path = '/register'..maxAge = 0..httpOnly = true);
        }
        redirect(response, result == 'verified' ? '/login' : '/register?result=invalid');
      } else if (path == '/forgot-password' && mail != null) {
        final fields = await formFields(request);
        final result = await store.requestPasswordReset(fields['email'] ?? '', english, mail, expectedOrigin);
        redirect(response, '/forgot-password?result=$result');
      } else if (path == '/reset-password') {
        final fields = await formFields(request);
        final result = await store.resetPassword(fields);
        redirect(response, result == 'saved' ? '/login' : '/forgot-password?result=invalid');
      } else if (path == '/register/start' || path == '/register/verify' || path == '/forgot-password') {
        response.statusCode = HttpStatus.serviceUnavailable;
      } else if (path.startsWith('/dashboard/groups/') || path.startsWith('/dashboard/bookings/') ||
          path.startsWith('/dashboard/settings/') || path == '/dashboard/schools/apply' ||
          path == '/provider/apply' || path.startsWith('/provider/rooms/') ||
          path == '/dashboard/schools/manage' || path == '/dashboard/schools/membership' ||
          path == '/dashboard/schools/classes/manage' || path == '/admin/review' ||
          path == '/admin/manage' || path == '/admin/partners/manage') {
        final user = await store.currentUser(request);
        if (user == null) {
          redirect(response, '/login');
        } else {
          try {
            final fields = await formFields(request);
            final result = switch (path) {
              '/dashboard/groups/create' => await store.createGroup(user.id, fields),
              '/dashboard/groups/edit' => await store.editGroup(user.id, fields),
              '/dashboard/groups/delete' => await store.deleteGroup(user.id, fields['id'] ?? ''),
              '/dashboard/groups/membership' => fields['intent'] == 'join' || fields['intent'] == 'leave'
                ? await store.changeMembership(user.id, fields['id'] ?? '', fields['intent'] == 'join') : 'invalid',
              '/dashboard/bookings/create' => await store.reserveRoom(user.id, fields, english ? 'en' : 'de'),
              '/dashboard/bookings/cancel' => await store.cancelBooking(user.id, fields['id'] ?? ''),
              '/dashboard/settings/name' => await store.changeDisplayName(user.id, fields['name'] ?? ''),
              '/dashboard/settings/password' => await store.changePassword(user.id,
                await store.currentSessionId(request), fields['current'] ?? '', fields['next'] ?? ''),
              '/dashboard/settings/revoke' => await (() async {
                final currentId = await store.currentSessionId(request);
                if (currentId != null) await store.revokeDevice(user.id, currentId, fields['id'] ?? '');
                return 'saved';
              })(),
              '/dashboard/schools/apply' => await store.submitSchoolApplication(user.id, fields),
              '/provider/apply' => await store.submitPartnerApplication(user.id, fields),
              '/provider/rooms/create' => await store.createRoom(user, fields),
              '/provider/rooms/rename' => await store.renameRoom(user, fields['id'] ?? '', fields['name'] ?? ''),
              '/provider/rooms/deactivate' => await store.deactivateRoom(user, fields['roomId'] ?? ''),
              '/provider/rooms/availability' => await store.addAvailability(user, fields),
              '/dashboard/schools/manage' => await store.manageSchool(user.id, fields),
              '/dashboard/schools/membership' => fields['intent'] == 'join' || fields['intent'] == 'leave'
                ? await store.changeSchoolGroupMembership(user.id, fields['schoolId'] ?? '',
                    fields['groupId'] ?? '', fields['intent'] == 'join') : 'invalid',
              '/dashboard/schools/classes/manage' => await store.manageClass(user.id, fields,
                registrationEnabled && mail != null),
              '/admin/review' => user.isAdmin &&
                  {'approveSchool', 'rejectSchool', 'approvePartner', 'rejectPartner'}.contains(fields['intent'])
                ? await store.reviewApplication(user.id, fields['id'] ?? '',
                    fields['intent']!.endsWith('School'), fields['intent']!.startsWith('approve')) : 'missing',
              '/admin/manage' => user.isAdmin ? await store.administer(user.id, fields) : 'missing',
              '/admin/partners/manage' => user.isAdmin ? await store.managePartnerProfile(user.id, fields) : 'missing',
              _ => 'invalid',
            };
            final schoolId = fields['schoolId'] ?? '';
            final target = path == '/admin/partners/manage' ? '/admin/partners' :
              path == '/admin/review' || path == '/admin/manage' ? '/admin' :
              path == '/dashboard/schools/classes/manage' ? '/dashboard/schools/$schoolId/classes' :
              path == '/dashboard/schools/manage' || path == '/dashboard/schools/membership'
              ? '/dashboard/schools/$schoolId' :
              path.startsWith('/dashboard/groups/') ? '/dashboard/groups' :
              path.startsWith('/dashboard/settings/') ? '/dashboard/settings' :
              path == '/dashboard/schools/apply' ? '/dashboard/schools/apply' :
              path == '/provider/apply' ? '/provider/apply' :
              path.startsWith('/provider/rooms/') ? '/provider' :
              path == '/dashboard/bookings/create' && result != 'created' ? '/dashboard/rooms' : '/dashboard/bookings';
            redirect(response, '$target?result=$result');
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
          if (email.length > 254 || password.length > 128 || email.isEmpty || password.isEmpty) {
            redirect(response, loginLocation(next: next, status: 'invalid'));
          } else {
            final user = await store.signIn(email, password, response);
            redirect(response, user == null ? loginLocation(next: next, status: 'invalid') : next ?? '/dashboard');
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
        final body = '<div class="stack narrow"><h1>${english ? 'System status' : 'Systemstatus'}</h1>'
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
        response.cookies.add(Cookie('language', english ? 'en' : 'de')
          ..path = '/'
          ..httpOnly = true
          ..sameSite = SameSite.lax);
      }
      final user = store == null ? null : await store.currentUser(request);
      RenderedPage page;
      if (path == '/login' && store != null) {
        final next = safeLoginReturn(request.uri.queryParameters['next']);
        if (user != null) {
          redirect(response, next ?? '/dashboard');
          await response.close();
          continue;
        }
        page = renderPage(path, english, content,
          bodyOverride: loginPage(english, next: next,
            invalid: request.uri.queryParameters['status'] == 'invalid' ||
                request.uri.queryParameters.containsKey('error'),
            signedOut: request.uri.queryParameters['status'] == 'signed-out'),
          titleOverride: english ? 'Sign in' : 'Anmelden', statusOverride: 200);
      } else if (path == '/logout' && store != null) {
        if (user == null) {
          redirect(response, loginLocation(status: 'signed-out'));
          await response.close();
          continue;
        }
        page = renderPage(path, english, content,
          bodyOverride: logoutPage(english),
          titleOverride: english ? 'Sign out' : 'Abmelden',
          statusOverride: 200, signedIn: true);
      } else if (path == '/register' && store != null && mail != null) {
        if (request.uri.queryParameters.containsKey('reset')) {
          response.cookies.add(Cookie('benconnect_pending_email', '')
            ..path = '/register'..maxAge = 0..httpOnly = true);
        }
        final pending = request.uri.queryParameters.containsKey('reset') ? null :
          request.cookies.where((cookie) => cookie.name == 'benconnect_pending_email').firstOrNull?.value;
        page = renderPage(path, english, content,
          bodyOverride: registerPage(english, enabled: registrationEnabled,
            pendingEmail: pending == null ? null : Uri.decodeComponent(pending),
            result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Create an account' : 'Konto erstellen', statusOverride: 200);
      } else if (path == '/forgot-password' && store != null && mail != null) {
        page = renderPage(path, english, content,
          bodyOverride: forgotPasswordPage(english, result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Reset your password' : 'Passwort zurücksetzen', statusOverride: 200);
      } else if (path == '/reset-password' && store != null) {
        page = renderPage(path, english, content,
          bodyOverride: resetPasswordPage(english,
            request.uri.queryParameters['email'], request.uri.queryParameters['token']),
          titleOverride: english ? 'Set a new password' : 'Neues Passwort festlegen', statusOverride: 200);
      } else if (path == '/dashboard' && user != null && store != null) {
        final groups = await store.dashboardGroups(user.id);
        final bookings = await store.upcomingBookings(user.id);
        page = renderPage(path, english, content,
          bodyOverride: dashboardPage(user, groups, bookings, english),
          titleOverride: 'Dashboard', statusOverride: 200, signedIn: true);
      } else if (path == '/dashboard/groups' && user != null && store != null) {
        final query = (request.uri.queryParameters['q'] ?? '').trim();
        final groups = await store.groups(user.id, query.length > 80 ? query.substring(0, 80) : query);
        page = renderPage(path, english, content,
          bodyOverride: groupsPage(groups, query, english, result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Study groups' : 'Lerngruppen', statusOverride: 200, signedIn: true);
      } else if (path == '/dashboard/rooms' && user != null && store != null) {
        final query = (request.uri.queryParameters['q'] ?? '').trim();
        final rooms = await store.rooms(query.length > 80 ? query.substring(0, 80) : query);
        final windows = <String, List<Map<String, dynamic>>>{};
        final options = <String, List<Map<String, dynamic>>>{};
        for (final room in rooms) {
          windows[room['id'] as String] = await store.windows(room['id'] as String);
          options[room['id'] as String] = await store.bookingOptions(room['id'] as String);
        }
        page = renderPage(path, english, content,
          bodyOverride: roomsPage(rooms, windows, options, query, english, result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Study rooms' : 'Lernräume', statusOverride: 200, signedIn: true);
      } else if ((path == '/dashboard/bookings' || path == '/dashboard/calendar') && user != null && store != null) {
        final calendar = path == '/dashboard/calendar';
        final bookings = await store.bookings(user.id, calendar: calendar);
        page = renderPage(path, english, content,
          bodyOverride: bookingsPage(bookings, calendar, english, result: request.uri.queryParameters['result']),
          titleOverride: calendar ? (english ? 'Calendar' : 'Kalender') : (english ? 'My bookings' : 'Meine Buchungen'),
          statusOverride: 200, signedIn: true);
      } else if (path == '/dashboard/settings' && user != null && store != null) {
        final currentId = await store.currentSessionId(request);
        final sessions = await store.sessions(user.id);
        page = renderPage(path, english, content,
          bodyOverride: settingsPage(user, currentId, sessions, english, result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Settings' : 'Einstellungen', statusOverride: 200, signedIn: true);
      } else if (path == '/dashboard/schools' && user != null && store != null) {
        final schools = await store.schoolMemberships(user.id);
        page = renderPage(path, english, content,
          bodyOverride: schoolsPage(schools, english),
          titleOverride: english ? 'My schools' : 'Meine Schulen', statusOverride: 200, signedIn: true);
      } else if (path == '/dashboard/schools/apply' && user != null && store != null) {
        final application = await store.schoolApplication(user.id);
        page = renderPage(path, english, content,
          bodyOverride: schoolApplicationPage(application, english, result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Apply for a school workspace' : 'Schule beantragen', statusOverride: 200, signedIn: true);
      } else if (path.startsWith('/dashboard/schools/') && path.split('/').length == 4 &&
          user != null && store != null) {
        final schoolId = path.split('/').last;
        final school = await store.schoolDetail(user.id, schoolId);
        if (school == null) {
          page = renderPage(path, english, content, statusOverride: 404, signedIn: true);
        } else {
          final groups = await store.schoolGroups(user.id, schoolId);
          final members = school['role'] == 'ADMIN' ? await store.schoolMembers(user.id, schoolId) : <Map<String, dynamic>>[];
          page = renderPage(path, english, content,
            bodyOverride: schoolDetailPage(school, groups, members, english,
              result: request.uri.queryParameters['result']),
            titleOverride: school['name'] as String, statusOverride: 200, signedIn: true);
        }
      } else if (path.startsWith('/dashboard/schools/') && path.endsWith('/classes') &&
          path.split('/').length == 5 && user != null && store != null) {
        final schoolId = path.split('/')[3];
        final school = await store.schoolDetail(user.id, schoolId);
        if (school == null) {
          page = renderPage(path, english, content, statusOverride: 404, signedIn: true);
        } else {
          final classes = await store.schoolClasses(user.id, schoolId, school['role'] as String);
          final roster = await store.schoolClassRoster(user.id, schoolId);
          final teachers = school['role'] == 'ADMIN' ? await store.schoolTeachers(user.id, schoolId) : <Map<String, dynamic>>[];
          page = renderPage(path, english, content,
            bodyOverride: classesPage(school, user.id, classes, roster, teachers, english,
              registrationEnabled && mail != null, result: request.uri.queryParameters['result']),
            titleOverride: english ? 'Classes' : 'Klassen', statusOverride: 200, signedIn: true);
        }
      } else if (path == '/provider/apply' && user != null && store != null) {
        final application = await store.partnerApplication(user.id);
        final membership = await store.hasProviderMembership(user.id);
        page = renderPage(path, english, content,
          bodyOverride: partnerApplicationPage(application, membership, english, result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Become a room provider' : 'Raumpartner werden', statusOverride: 200, signedIn: true);
      } else if (path == '/provider' && user != null && store != null) {
        final providers = await store.providers(user);
        final rooms = <String, List<Map<String, dynamic>>>{};
        final windows = <String, List<Map<String, dynamic>>>{};
        for (final provider in providers) {
          final providerId = provider['id'] as String;
          rooms[providerId] = await store.providerRooms(user, providerId);
          for (final room in rooms[providerId]!) {
            windows[room['id'] as String] = await store.windows(room['id'] as String);
          }
        }
        final number = request.uri.queryParameters['number'];
        final booking = number == null ? null : await store.providerBooking(user, number);
        page = renderPage(path, english, content,
          bodyOverride: providerPage(providers, rooms, windows, booking, number, english,
            result: request.uri.queryParameters['result']),
          titleOverride: english ? 'Room provider portal' : 'Raumpartnerportal',
          statusOverride: 200, signedIn: true);
      } else if (path == '/partners' && store != null) {
        final profiles = await store.partnerProfiles();
        final language = content[english ? 'en' : 'de'] as Map<String, dynamic>;
        final info = (language['pages'] as Map<String, dynamic>)['partners'] as List<dynamic>;
        page = renderPage(path, english, content,
          bodyOverride: publicBody('partners', english, content, info[0] as String, info[1] as String) + partnerProfiles(profiles, english),
          signedIn: user != null);
      } else if (path == '/admin' && user != null && store != null) {
        if (!user.isAdmin) {
          page = renderPage(path, english, content, statusOverride: 404, signedIn: true);
        } else {
          final schoolApps = await store.pendingSchoolApplications();
          final partnerApps = await store.pendingPartnerApplications();
          final users = await store.adminUsers();
          final groups = await store.adminGroups();
          final providers = await store.adminProviders();
          final rooms = await store.adminRooms();
          final schools = await store.adminSchools();
          final bookings = await store.adminBookings();
          page = renderPage(path, english, content,
            bodyOverride: adminPage(schoolApps, partnerApps, adminId: user.id,
              users: users, groups: groups, providers: providers, rooms: rooms,
              allSchools: schools, bookings: bookings, result: request.uri.queryParameters['result']),
            titleOverride: 'Verwaltung', statusOverride: 200, signedIn: true);
        }
      } else if (path == '/admin/partners' && user != null && user.isAdmin && store != null) {
        final profiles = await store.adminPartnerProfiles();
        page = renderPage(path, english, content,
          bodyOverride: adminPartnerProfilesPage(profiles, request.uri.queryParameters['result']),
          titleOverride: 'Partnerprofile', statusOverride: 200, signedIn: true);
      } else if ((path.startsWith('/dashboard') || path == '/provider' || path.startsWith('/provider/') ||
          path == '/admin' || path.startsWith('/admin/')) &&
          store != null && user == null) {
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
