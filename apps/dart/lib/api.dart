import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'data.dart';
import 'website_ai.dart' as website;

typedef ApiResult = ({int status, Object? body});

ApiResult apiError(String code, int status) =>
  (status: status, body: {'error': {'code': code}});

bool validUuid(String value) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
  .hasMatch(value);

Future<Object?> boundedJson(HttpRequest request, int limit) async {
  if (request.headers.contentType?.mimeType != 'application/json' ||
      request.contentLength > limit) throw const FormatException('Invalid JSON body');
  final bytes = BytesBuilder(copy: false);
  await for (final part in request) {
    bytes.add(part);
    if (bytes.length > limit) throw const FormatException('JSON body too large');
  }
  return jsonDecode(utf8.decode(bytes.takeBytes()));
}

Future<ApiResult> handleApi(HttpRequest request, DataStore store, UserAccount user) async {
  final segments = request.uri.pathSegments.skip(2).toList();
  if (segments.length > 3) return apiError('not_found', 404);
  final resource = segments.isEmpty ? '' : segments[0];
  final id = segments.length > 1 ? segments[1] : null;
  final action = segments.length > 2 ? segments[2] : null;
  if (request.method == 'GET') {
    if (resource == 'groups' && id == null) {
      final query = (request.uri.queryParameters['q'] ?? '').trim();
      final groups = await store.groups(user.id, query.length > 80 ? query.substring(0, 80) : query);
      return (status: 200, body: groups.map((group) => {
        ...group, 'joined': group['owner'] != null,
      }).toList());
    }
    if (resource == 'website-ai' && id == 'balance' && action == null) {
      final result = await website.tutorBalance(store, user.id);
      return (status: result.status, body: result.body);
    }
    if (resource == 'rooms' && id == null) {
      final query = (request.uri.queryParameters['q'] ?? '').trim();
      return (status: 200, body: await store.apiRooms(query.length > 80 ? query.substring(0, 80) : query));
    }
    if (resource == 'bookings' && action == null) {
      if (id != null && !validUuid(id)) return apiError('not_found', 404);
      final result = await store.apiBookings(user.id, id);
      if (id != null) return result.isEmpty ? apiError('not_found', 404) : (status: 200, body: result.first);
      return (status: 200, body: result);
    }
  }
  if (request.method == 'POST' && resource == 'groups') {
    if (id == null && action == null) {
      Object? payload;
      try { payload = await boundedJson(request, 4096); }
      catch (_) { return apiError('invalid_group', 422); }
      if (payload is! Map<String, dynamic> || payload.length != 4 ||
          payload['name'] is! String || payload['description'] is! String ||
          payload['subject'] is! String || payload['capacity'] is! int) {
        return apiError('invalid_group', 422);
      }
      final result = await store.createGroup(user.id, {
        'name': payload['name'] as String,
        'description': payload['description'] as String,
        'subject': payload['subject'] as String,
        'capacity': '${payload['capacity']}',
      });
      return result == 'created' ? (status: 201, body: {'created': true}) : apiError('invalid_group', 422);
    }
    if (id != null && validUuid(id) && (action == 'join' || action == 'leave')) {
      final result = await store.changeMembership(user.id, id, action == 'join');
      return switch (result) {
        'join' || 'leave' => (status: 204, body: null),
        'missing' => apiError('group_not_found', 404),
        'full' || 'owner' => apiError(result, 409),
        _ => apiError('invalid_group', 422),
      };
    }
    if (id != null && validUuid(id) && action == 'delete') {
      final result = await store.deleteGroup(user.id, id);
      return result == 'deleted'
          ? (status: 204, body: null)
          : apiError('group_not_found', 404);
    }
  }
  if (request.method == 'POST' && resource == 'website-ai' && action == null) {
    if (id == 'tutors') {
      if (request.contentLength > 0) return apiError('invalid_tutor_registration', 422);
      final result = await website.registerTutor(store, user.id);
      return (status: result.status, body: result.body);
    }
    if (id == 'generations') {
      Object? payload;
      try { payload = await boundedJson(request, 25000); }
      catch (_) { return apiError('invalid_generation', 422); }
      if (payload is! Map<String, dynamic> || payload.length != 2 ||
          payload['requestKey'] is! String || payload['prompt'] is! String ||
          !validUuid(payload['requestKey'] as String) ||
          (payload['prompt'] as String).trim().isEmpty ||
          (payload['prompt'] as String).trim().length > 4000) {
        return apiError('invalid_generation', 422);
      }
      final result = await website.generateWebsite(store, user.id,
        payload['requestKey'] as String, (payload['prompt'] as String).trim());
      return (status: result.status, body: result.body);
    }
  }
  if (request.method == 'POST' && resource == 'bookings') {
    if (id != null && action == 'cancel' && validUuid(id)) {
      final outcome = await store.cancelBooking(user.id, id);
      return switch (outcome) {
        'cancelled' => (status: 204, body: null),
        'booking_not_found' => apiError(outcome, 404),
        _ => apiError(outcome, 409),
      };
    }
    if (id != null || action != null) return apiError('not_found', 404);
    Object? payload;
    try { payload = await boundedJson(request, 16384); } catch (_) {
      return apiError('invalid_booking', 422);
    }
    if (payload is! Map<String, dynamic> ||
        payload.keys.toSet().difference({'roomId', 'requestKey', 'start', 'end', 'attendees'}).isNotEmpty ||
        payload.length != 5 || payload['roomId'] is! String || payload['requestKey'] is! String ||
        payload['start'] is! String || payload['end'] is! String || payload['attendees'] is! int) {
      return apiError('invalid_booking', 422);
    }
    final startText = payload['start'] as String;
    final endText = payload['end'] as String;
    final start = DateTime.tryParse(startText)?.toUtc();
    final end = DateTime.tryParse(endText)?.toUtc();
    if (!validUuid(payload['roomId'] as String) || !validUuid(payload['requestKey'] as String) ||
        !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(startText) ||
        !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(endText) ||
        start == null || end == null || payload['attendees'] < 1 || payload['attendees'] > 100) {
      return apiError('invalid_booking', 422);
    }
    final minutes = end.difference(start).inMinutes;
    if (minutes < 15 || minutes > 120 || end.difference(start) != Duration(minutes: minutes)) {
      return apiError('invalid_booking', 422);
    }
    final previous = await store.apiBookingByKey(user.id, payload['requestKey'] as String);
    final outcome = await store.reserveRoom(user.id, {
      'roomId': payload['roomId'] as String, 'requestKey': payload['requestKey'] as String,
      'start': start.toIso8601String(), 'duration': '$minutes',
      'attendees': '${payload['attendees']}',
    }, request.headers.value('accept-language')?.toLowerCase().startsWith('en') == true ? 'en' : 'de');
    if (outcome != 'created') {
      final status = switch (outcome) {
        'invalid_booking' || 'outside_booking_window' => 422,
        'room_not_found' => 404,
        _ => 409,
      };
      return apiError(outcome, status);
    }
    final booking = await store.apiBookingByKey(user.id, payload['requestKey'] as String);
    return (status: previous == null ? 201 : 200, body: booking);
  }
  return apiError('not_found', 404);
}

String encodeApi(Object? data) => jsonEncode(data, toEncodable: (value) =>
  value is DateTime ? value.toUtc().toIso8601String() : value.toString());
