import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:postgres/postgres.dart';

import 'data.dart';

typedef WebsiteResult = ({int status, Object body});

WebsiteResult websiteError(String code, int status) => (
  status: status,
  body: {
    'error': {'code': code},
  },
);

Future<WebsiteResult> tutorBalance(DataStore store, String userId) async {
  if (await store.tutorApplicationStatus(userId) != 'APPROVED') {
    return websiteError('tutor_required', 403);
  }
  final wallet = await store.rows(
    'SELECT points FROM "TutorWallet" WHERE "userId" = @userId',
    {'userId': userId},
  );
  if (wallet.isEmpty) return websiteError('tutor_required', 403);
  return (
    status: 200,
    body: {'points': wallet.first['points'], 'generationCost': 1},
  );
}

Future<WebsiteResult> registerTutor(DataStore store, String userId) async {
  if (await store.tutorApplicationStatus(userId) != 'APPROVED') {
    return websiteError('tutor_required', 403);
  }
  final wallet = await store.pool.runTx((tx) async {
    final user = await tx.execute(
      Sql.named('''
      SELECT id FROM "User" WHERE id = @userId AND "emailVerified" = true
    '''),
      parameters: {'userId': userId},
    );
    if (user.isEmpty) return null;
    await tx.execute(
      Sql.named('''
      INSERT INTO "TutorWallet" ("userId", points) VALUES (@userId, 0) ON CONFLICT DO NOTHING
    '''),
      parameters: {'userId': userId},
    );
    return tx.execute(
      Sql.named('SELECT points FROM "TutorWallet" WHERE "userId" = @userId'),
      parameters: {'userId': userId},
    );
  });
  if (wallet == null) return websiteError('unauthenticated', 401);
  return (status: 200, body: {'points': wallet.first.toColumnMap()['points']});
}

Future<String?> _websiteModel(String prompt, Uri endpoint, String key) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
  try {
    final request = await client
        .postUrl(endpoint)
        .timeout(const Duration(seconds: 25));
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    request.headers.set('Authorization', 'Bearer $key');
    request.write(jsonEncode({'prompt': prompt}));
    final response = await request.close().timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) return null;
    final body = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 25))) {
      body.add(chunk);
      if (body.length > 1300000) return null;
    }
    final decoded = jsonDecode(utf8.decode(body.takeBytes()));
    if (decoded is! Map<String, dynamic> || decoded['html'] is! String)
      return null;
    final html = (decoded['html'] as String).trim();
    return html.isNotEmpty && html.length <= 200000 ? html : null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

Future<WebsiteResult> generateWebsite(
  DataStore store,
  String userId,
  String requestKey,
  String prompt,
) async {
  if (await store.tutorApplicationStatus(userId) != 'APPROVED') {
    return websiteError('tutor_required', 403);
  }
  final endpoint = Uri.tryParse(Platform.environment['WEBSITE_AI_URL'] ?? '');
  final key = Platform.environment['WEBSITE_AI_API_KEY'];
  if (endpoint == null ||
      endpoint.scheme != 'https' ||
      endpoint.host.isEmpty ||
      endpoint.userInfo.isNotEmpty ||
      key == null ||
      key.trim().isEmpty) {
    return websiteError('model_unavailable', 503);
  }
  final promptHash = sha256.convert(utf8.encode(prompt)).toString();
  final reservation = await store.pool.runTx((tx) async {
    final wallet = await tx.execute(
      Sql.named('''
      SELECT points FROM "TutorWallet" WHERE "userId" = @userId FOR UPDATE
    '''),
      parameters: {'userId': userId},
    );
    if (wallet.isEmpty) return 'tutor_required';
    final expired = await tx.execute(
      Sql.named('''
      UPDATE "WebsiteGeneration" SET status = 'FAILED'
      WHERE "userId" = @userId AND status = 'RUNNING' AND "expiresAt" <= now()
      RETURNING "requestKey"
    '''),
      parameters: {'userId': userId},
    );
    if (expired.isNotEmpty) {
      await tx.execute(
        Sql.named('''
        UPDATE "TutorWallet" SET points = points + @refund WHERE "userId" = @userId
      '''),
        parameters: {'refund': expired.length, 'userId': userId},
      );
    }
    final existing = await tx.execute(
      Sql.named('''
      SELECT "promptHash", cast(status as text) AS status, html
      FROM "WebsiteGeneration" WHERE "userId" = @userId AND "requestKey" = @requestKey
    '''),
      parameters: {'userId': userId, 'requestKey': requestKey},
    );
    if (existing.isNotEmpty) {
      final run = existing.first.toColumnMap();
      if (run['promptHash'] != promptHash) return 'request_key_conflict';
      if (run['status'] == 'RUNNING') return 'generation_in_progress';
      if (run['status'] == 'FAILED') return 'generation_failed';
      return 'existing:${run['html']}';
    }
    if ((wallet.first.toColumnMap()['points'] as int) + expired.length < 1)
      return 'insufficient_points';
    await tx.execute(
      Sql.named('''
      INSERT INTO "WebsiteGeneration" ("userId", "requestKey", "promptHash", status, "expiresAt")
      VALUES (@userId, @requestKey, @promptHash, 'RUNNING', now() + interval '120 seconds')
    '''),
      parameters: {
        'userId': userId,
        'requestKey': requestKey,
        'promptHash': promptHash,
      },
    );
    await tx.execute(
      Sql.named('''
      UPDATE "TutorWallet" SET points = points - 1 WHERE "userId" = @userId
    '''),
      parameters: {'userId': userId},
    );
    return 'reserved';
  });
  if (reservation.startsWith('existing:')) {
    return (status: 200, body: {'html': reservation.substring(9)});
  }
  if (reservation != 'reserved') {
    return websiteError(reservation, switch (reservation) {
      'tutor_required' => 403,
      'generation_failed' => 502,
      _ => 409,
    });
  }
  final html = await _websiteModel(prompt, endpoint, key);
  final completed = await store.pool.runTx((tx) async {
    await tx.execute(
      Sql.named(
        'SELECT points FROM "TutorWallet" WHERE "userId" = @userId FOR UPDATE',
      ),
      parameters: {'userId': userId},
    );
    if (html != null) {
      final success = await tx.execute(
        Sql.named('''
        UPDATE "WebsiteGeneration" SET html = @html, status = 'SUCCEEDED'
        WHERE "userId" = @userId AND "requestKey" = @requestKey
          AND status = 'RUNNING' AND "expiresAt" > now() RETURNING "requestKey"
      '''),
        parameters: {'html': html, 'userId': userId, 'requestKey': requestKey},
      );
      if (success.isNotEmpty) return true;
    }
    final failed = await tx.execute(
      Sql.named('''
      UPDATE "WebsiteGeneration" SET status = 'FAILED'
      WHERE "userId" = @userId AND "requestKey" = @requestKey
        AND status = 'RUNNING' RETURNING "requestKey"
    '''),
      parameters: {'userId': userId, 'requestKey': requestKey},
    );
    if (failed.isNotEmpty) {
      await tx.execute(
        Sql.named('''
        UPDATE "TutorWallet" SET points = points + 1 WHERE "userId" = @userId
      '''),
        parameters: {'userId': userId},
      );
    }
    return false;
  });
  return completed
      ? (status: 201, body: {'html': html!})
      : websiteError('generation_failed', 502);
}
