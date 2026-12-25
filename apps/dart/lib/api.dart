import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'data.dart';
import 'logo.dart';
import 'tutor_pages.dart';
import 'website_ai.dart' as website;

typedef ApiResult = ({int status, Object? body});

ApiResult apiError(String code, int status) => (
  status: status,
  body: {
    'error': {'code': code},
  },
);

Map<String, String>? apiFields(Object? payload) {
  if (payload is! Map<String, dynamic> || payload.length > 20) return null;
  final fields = <String, String>{};
  for (final entry in payload.entries) {
    if (entry.key.length > 64 || entry.value == null) return null;
    final value = entry.value;
    if (value is! String && value is! num && value is! bool) return null;
    final text =
        value is bool &&
            {'authorized', 'free', 'openAccess'}.contains(entry.key)
        ? (value ? 'on' : '')
        : value.toString();
    if (text.length > 4096) return null;
    fields[entry.key] = text;
  }
  return fields;
}

bool validUuid(String value) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
).hasMatch(value);

Future<Object?> boundedJson(HttpRequest request, int limit) async {
  if (request.headers.contentType?.mimeType != 'application/json' ||
      request.contentLength > limit)
    throw const FormatException('Invalid JSON body');
  final bytes = BytesBuilder(copy: false);
  await for (final part in request) {
    bytes.add(part);
    if (bytes.length > limit)
      throw const FormatException('JSON body too large');
  }
  return jsonDecode(utf8.decode(bytes.takeBytes()));
}

Future<ApiResult> handleApi(
  HttpRequest request,
  DataStore store,
  UserAccount user, {
  String? sessionId,
  bool allowNewAccounts = false,
}) async {
  final segments = request.uri.pathSegments.skip(2).toList();
  if (segments.length > 3) return apiError('not_found', 404);
  final resource = segments.isEmpty ? '' : segments[0];
  final id = segments.length > 1 ? segments[1] : null;
  final action = segments.length > 2 ? segments[2] : null;
  if (resource == 'groups' && action == 'messages') {
    if (id == null || !validUuid(id)) return apiError('group_not_found', 404);
    if (request.method == 'GET') {
      final before = request.uri.queryParameters['before'];
      if (before != null && !validUuid(before))
        return apiError('invalid_cursor', 422);
      final chat = await store.groupChat(user.id, id, before);
      return chat == null
          ? apiError('group_not_found', 404)
          : (
              status: 200,
              body: {'messages': chat.messages, 'nextBefore': chat.nextBefore},
            );
    }
    if (request.method == 'POST') {
      Object? payload;
      try {
        payload = await boundedJson(request, 16384);
      } on FormatException {
        return apiError('invalid_message', 422);
      }
      if (payload is! Map<String, dynamic> ||
          payload.length != 1 ||
          payload['text'] is! String) {
        return apiError('invalid_message', 422);
      }
      final result = await store.sendGroupMessage(
        user,
        id,
        payload['text'] as String,
      );
      return switch (result.status) {
        'sent' => (status: 201, body: result.message),
        'missing' => apiError('group_not_found', 404),
        _ => apiError('invalid_message', 422),
      };
    }
    return apiError('method_not_allowed', 405);
  }
  final extended = await appResource(
    request,
    store,
    user,
    resource,
    id,
    action,
    sessionId: sessionId,
    allowNewAccounts: allowNewAccounts,
  );
  if (extended != null) return extended;
  if (request.method == 'GET') {
    if (resource == 'groups' && id == null) {
      final query = (request.uri.queryParameters['q'] ?? '').trim();
      final groups = await store.groups(
        user.id,
        query.length > 80 ? query.substring(0, 80) : query,
      );
      return (
        status: 200,
        body: groups
            .map((group) => {...group, 'joined': group['owner'] != null})
            .toList(),
      );
    }
    if (resource == 'group-invitations' && id == null) {
      return (status: 200, body: await store.groupInvitations(user.id));
    }
    if (resource == 'groups' &&
        id != null &&
        validUuid(id) &&
        action == 'invitations') {
      if (await store.managedPublicGroup(user.id, id) == null) {
        return apiError('group_not_found', 404);
      }
      final query = (request.uri.queryParameters['q'] ?? '').trim();
      if (query.length < 3 || query.length > 80) {
        return apiError('invalid_query', 422);
      }
      return (
        status: 200,
        body: await store.groupInviteCandidates(user.id, id, query),
      );
    }
    if (resource == 'groups' &&
        id != null &&
        validUuid(id) &&
        action == 'invite-links') {
      if (await store.managedPublicGroup(user.id, id) == null) {
        return apiError('group_not_found', 404);
      }
      return (status: 200, body: await store.groupInviteLinks(user.id, id));
    }
    if (resource == 'website-ai' && id == 'balance' && action == null) {
      final result = await website.tutorBalance(store, user.id);
      return (status: result.status, body: result.body);
    }
    if (resource == 'website-ai' && id == 'page' && action == null) {
      final result = await currentTutorPage(store, user.id);
      return (status: result.status, body: result.body);
    }
    if (resource == 'rooms' && id == null) {
      final query = (request.uri.queryParameters['q'] ?? '').trim();
      return (
        status: 200,
        body: await store.apiRooms(
          query.length > 80 ? query.substring(0, 80) : query,
        ),
      );
    }
    if (resource == 'bookings' && action == null) {
      if (id != null && !validUuid(id)) return apiError('not_found', 404);
      final result = await store.apiBookings(user.id, id);
      if (id != null)
        return result.isEmpty
            ? apiError('not_found', 404)
            : (status: 200, body: result.first);
      return (status: 200, body: result);
    }
  }
  if (request.method == 'POST' && resource == 'groups') {
    if (id == null && action == null) {
      Object? payload;
      try {
        payload = await boundedJson(request, 4096);
      } catch (_) {
        return apiError('invalid_group', 422);
      }
      if (payload is! Map<String, dynamic> ||
          payload.length != 4 ||
          payload['name'] is! String ||
          payload['description'] is! String ||
          payload['subject'] is! String ||
          payload['capacity'] is! int) {
        return apiError('invalid_group', 422);
      }
      final result = await store.createGroup(user.id, {
        'name': payload['name'] as String,
        'description': payload['description'] as String,
        'subject': payload['subject'] as String,
        'capacity': '${payload['capacity']}',
      });
      return result == 'created'
          ? (status: 201, body: {'created': true})
          : apiError('invalid_group', 422);
    }
    if (id != null &&
        validUuid(id) &&
        (action == 'join' || action == 'leave')) {
      final result = await store.changeMembership(
        user.id,
        id,
        action == 'join',
      );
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
  if (request.method == 'POST' &&
      resource == 'groups' &&
      id != null &&
      validUuid(id) &&
      action == 'invitations') {
    Object? payload;
    try {
      payload = await boundedJson(request, 4096);
    } catch (_) {
      return apiError('invalid_invitation', 422);
    }
    if (payload is! Map<String, dynamic> ||
        payload.length != 1 ||
        payload['userId'] is! String) {
      return apiError('invalid_invitation', 422);
    }
    final result = await store.inviteToGroup(
      user.id,
      id,
      payload['userId'] as String,
    );
    return switch (result) {
      'invited' => (status: 201, body: {'invited': true}),
      'missing' => apiError('group_not_found', 404),
      'unknown' => apiError('invitee_not_found', 404),
      'member' || 'duplicate' || 'full' => apiError(result, 409),
      _ => apiError('invalid_invitation', 422),
    };
  }
  if (request.method == 'POST' &&
      resource == 'groups' &&
      id != null &&
      validUuid(id) &&
      action == 'invite-links') {
    final token = await store.createGroupInviteLink(user.id, id);
    if (token == null) return apiError('group_not_found', 404);
    final origin = Platform.environment['APP_ORIGIN'];
    final path = '/dashboard/groups/join/$token';
    return (
      status: 201,
      body: {
        'token': token,
        'path': path,
        'url': origin == null ? null : '$origin$path',
      },
    );
  }
  if (request.method == 'POST' &&
      resource == 'group-invitations' &&
      id != null &&
      validUuid(id) &&
      (action == 'accept' || action == 'decline')) {
    final result = await store.respondToGroupInvitation(
      user.id,
      id,
      action == 'accept',
    );
    return switch (result) {
      'joined' || 'declined' => (status: 204, body: null),
      'full' => apiError('full', 409),
      'missing' => apiError('invitation_not_found', 404),
      _ => apiError('invalid_invitation', 422),
    };
  }
  if (request.method == 'POST' &&
      resource == 'group-invite-links' &&
      id != null &&
      validUuid(id) &&
      action == 'revoke') {
    final result = await store.revokeGroupInviteLink(user.id, id);
    return result == 'revoked'
        ? (status: 204, body: null)
        : apiError('invite_link_not_found', 404);
  }
  if (request.method == 'POST' &&
      resource == 'group-invite-links' &&
      id == 'redeem' &&
      action == null) {
    Object? payload;
    try {
      payload = await boundedJson(request, 4096);
    } catch (_) {
      return apiError('invalid_invite_link', 422);
    }
    if (payload is! Map<String, dynamic> ||
        payload.length != 1 ||
        payload['token'] is! String) {
      return apiError('invalid_invite_link', 422);
    }
    final result = await store.redeemGroupInviteLink(
      user.id,
      payload['token'] as String,
    );
    return switch (result) {
      'joined' => (status: 204, body: null),
      'member' || 'full' => apiError(result, 409),
      _ => apiError('invite_link_not_found', 404),
    };
  }
  if (request.method == 'POST' && resource == 'website-ai' && action == null) {
    if (id == 'tutors') {
      if (request.contentLength > 0)
        return apiError('invalid_tutor_registration', 422);
      final result = await website.registerTutor(store, user.id);
      return (status: result.status, body: result.body);
    }
    if (id == 'generations') {
      Object? payload;
      try {
        payload = await boundedJson(request, 25000);
      } catch (_) {
        return apiError('invalid_generation', 422);
      }
      if (payload is! Map<String, dynamic> ||
          payload.length != 2 ||
          payload['requestKey'] is! String ||
          payload['prompt'] is! String ||
          !validUuid(payload['requestKey'] as String) ||
          (payload['prompt'] as String).trim().isEmpty ||
          (payload['prompt'] as String).trim().length > 4000) {
        return apiError('invalid_generation', 422);
      }
      final result = await website.generateWebsite(
        store,
        user.id,
        payload['requestKey'] as String,
        (payload['prompt'] as String).trim(),
      );
      return (status: result.status, body: result.body);
    }
  }
  if (resource == 'website-ai' && id == 'page' && action == null) {
    if (request.method == 'POST') {
      Object? payload;
      try {
        payload = await boundedJson(request, 1024);
      } catch (_) {
        return apiError('invalid_page', 422);
      }
      if (payload is! Map<String, dynamic> ||
          payload.length != 2 ||
          payload['slug'] is! String ||
          payload['requestKey'] is! String ||
          !validUuid(payload['requestKey'] as String)) {
        return apiError('invalid_page', 422);
      }
      final result = await publishTutorPage(
        store,
        user.id,
        slug: (payload['slug'] as String).trim(),
        requestKey: payload['requestKey'] as String,
      );
      return (status: result.status, body: result.body);
    }
    if (request.method == 'DELETE') {
      final result = await unpublishTutorPage(store, user.id);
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
    try {
      payload = await boundedJson(request, 16384);
    } catch (_) {
      return apiError('invalid_booking', 422);
    }
    if (payload is! Map<String, dynamic> ||
        payload.keys.toSet().difference({
          'roomId',
          'requestKey',
          'start',
          'end',
          'attendees',
        }).isNotEmpty ||
        payload.length != 5 ||
        payload['roomId'] is! String ||
        payload['requestKey'] is! String ||
        payload['start'] is! String ||
        payload['end'] is! String ||
        payload['attendees'] is! int) {
      return apiError('invalid_booking', 422);
    }
    final startText = payload['start'] as String;
    final endText = payload['end'] as String;
    final start = DateTime.tryParse(startText)?.toUtc();
    final end = DateTime.tryParse(endText)?.toUtc();
    if (!validUuid(payload['roomId'] as String) ||
        !validUuid(payload['requestKey'] as String) ||
        !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(startText) ||
        !RegExp(r'(Z|[+-]\d\d:\d\d)$').hasMatch(endText) ||
        start == null ||
        end == null ||
        payload['attendees'] < 1 ||
        payload['attendees'] > 100) {
      return apiError('invalid_booking', 422);
    }
    final minutes = end.difference(start).inMinutes;
    if (minutes < 15 ||
        minutes > 120 ||
        end.difference(start) != Duration(minutes: minutes)) {
      return apiError('invalid_booking', 422);
    }
    final previous = await store.apiBookingByKey(
      user.id,
      payload['requestKey'] as String,
    );
    final outcome = await store.reserveRoom(
      user.id,
      {
        'roomId': payload['roomId'] as String,
        'requestKey': payload['requestKey'] as String,
        'start': start.toIso8601String(),
        'duration': '$minutes',
        'attendees': '${payload['attendees']}',
      },
      request.headers
                  .value('accept-language')
                  ?.toLowerCase()
                  .startsWith('en') ==
              true
          ? 'en'
          : 'de',
    );
    if (outcome != 'created') {
      final status = switch (outcome) {
        'invalid_booking' || 'outside_booking_window' => 422,
        'room_not_found' => 404,
        _ => 409,
      };
      return apiError(outcome, status);
    }
    final booking = await store.apiBookingByKey(
      user.id,
      payload['requestKey'] as String,
    );
    return (status: previous == null ? 201 : 200, body: booking);
  }
  return apiError('not_found', 404);
}

String encodeApi(Object? data) => jsonEncode(
  data,
  toEncodable: (value) =>
      value is DateTime ? value.toUtc().toIso8601String() : value.toString(),
);

ApiResult appActionResult(String result) {
  if ({
    'saved',
    'created',
    'edited',
    'deleted',
    'submitted',
    'renamed',
    'deactivated',
    'availability',
    'join',
    'leave',
    'cancelled',
    'accountCreated',
  }.contains(result)) {
    return (
      status: result == 'created' || result == 'accountCreated' ? 201 : 200,
      body: {'result': result},
    );
  }
  final status = switch (result) {
    'invalid' || 'logo' => 422,
    'missing' ||
    'denied' ||
    'account' ||
    'memberMissing' ||
    'teacherMissing' => 404,
    'registrationClosed' => 503,
    _ => 409,
  };
  return apiError(result, status);
}

Future<ApiResult?> appResource(
  HttpRequest request,
  DataStore store,
  UserAccount user,
  String resource,
  String? id,
  String? action, {
  String? sessionId,
  bool allowNewAccounts = false,
}) async {
  if (request.method == 'GET') {
    if (resource == 'me' && id == null) {
      return (
        status: 200,
        body: {
          'id': user.id,
          'name': user.name,
          'email': user.email,
          'isAdmin': user.isAdmin,
        },
      );
    }
    if (resource == 'me' && id == 'sessions' && action == null) {
      final sessions = await store.sessions(user.id);
      return (
        status: 200,
        body: sessions
            .map(
              (session) => {...session, 'current': session['id'] == sessionId},
            )
            .toList(),
      );
    }
    if (resource == 'dashboard' && id == null) {
      return (
        status: 200,
        body: {
          'groups': await store.dashboardGroups(user.id),
          'upcomingBookings': await store.upcomingBookings(user.id),
        },
      );
    }
    if (resource == 'calendar' && id == null) {
      return (status: 200, body: await store.calendarEvents(user.id));
    }
    if (resource == 'partners' && id == null) {
      return (status: 200, body: await store.partnerProfiles());
    }
    if (resource == 'rooms' && id != null && validUuid(id) && action == null) {
      final room = await store.apiRoom(id);
      return room == null
          ? apiError('not_found', 404)
          : (status: 200, body: room);
    }
    if (resource == 'rooms' &&
        id != null &&
        validUuid(id) &&
        action == 'options') {
      if (await store.apiRoom(id) == null) return apiError('not_found', 404);
      return (status: 200, body: await store.bookingOptions(id));
    }
    if (resource == 'schools' && id == null) {
      return (status: 200, body: await store.schoolMemberships(user.id));
    }
    if (resource == 'schools' && id == 'application' && action == null) {
      return (
        status: 200,
        body: {'application': await store.schoolApplication(user.id)},
      );
    }
    if (resource == 'schools' && id != null && validUuid(id)) {
      final school = await store.schoolDetail(user.id, id);
      if (school == null) return apiError('not_found', 404);
      if (action == null) return (status: 200, body: school);
      if (action == 'groups')
        return (status: 200, body: await store.schoolGroups(user.id, id));
      if (action == 'members')
        return (status: 200, body: await store.schoolMembers(user.id, id));
      if (action == 'classes')
        return (
          status: 200,
          body: {
            'classes': await store.schoolClasses(
              user.id,
              id,
              school['role'] as String,
            ),
            'roster': await store.schoolClassRoster(user.id, id),
            'teachers': school['role'] == 'ADMIN'
                ? await store.schoolTeachers(user.id, id)
                : [],
          },
        );
    }
    if (resource == 'providers' && id == null) {
      return (status: 200, body: await store.providers(user));
    }
    if (resource == 'providers' && id == 'application' && action == null) {
      return (
        status: 200,
        body: {
          'application': await store.partnerApplication(user.id),
          'member': await store.hasProviderMembership(user.id),
        },
      );
    }
    if (resource == 'providers' && id == 'bookings' && action != null) {
      final booking = await store.providerBooking(user, action);
      return booking == null
          ? apiError('not_found', 404)
          : (status: 200, body: booking);
    }
    if (resource == 'providers' && id != null && validUuid(id)) {
      final providers = await store.providers(user);
      if (!providers.any((provider) => provider['id'] == id))
        return apiError('not_found', 404);
      if (action == 'rooms') {
        final rooms = await store.providerRooms(user, id);
        return (status: 200, body: rooms);
      }
      if (action == null)
        return (
          status: 200,
          body: providers.firstWhere((provider) => provider['id'] == id),
        );
    }
    if (resource == 'admin' && user.isAdmin && id != null && action == null) {
      final data = switch (id) {
        'users' => await store.adminUsers(),
        'groups' => await store.adminGroups(),
        'providers' => await store.adminProviders(),
        'rooms' => await store.adminRooms(),
        'schools' => await store.adminSchools(),
        'bookings' => await store.adminBookings(),
        'partners' => await store.adminPartnerProfiles(),
        'applications' => {
          'schools': await store.pendingSchoolApplications(),
          'providers': await store.pendingPartnerApplications(),
        },
        _ => null,
      };
      if (data != null) return (status: 200, body: data);
    }
    if (resource == 'admin' && !user.isAdmin) return apiError('not_found', 404);
  }
  if (request.method != 'POST') return null;
  if (resource == 'admin' && id == 'partners' && action == 'logo') {
    if (!user.isAdmin) return apiError('not_found', 404);
    Object? payload;
    try {
      payload = await boundedJson(request, 430000);
    } catch (_) {
      return apiError('invalid_logo', 422);
    }
    if (payload is! Map<String, dynamic> ||
        payload.length != 3 ||
        payload['id'] is! String ||
        !validUuid(payload['id'] as String) ||
        payload['mime'] is! String ||
        payload['data'] is! String ||
        !{'image/png', 'image/jpeg', 'image/webp'}.contains(payload['mime'])) {
      return apiError('invalid_logo', 422);
    }
    Uint8List bytes;
    try {
      bytes = base64Decode(payload['data'] as String);
    } catch (_) {
      return apiError('invalid_logo', 422);
    }
    if (bytes.isEmpty || bytes.length > 300 * 1024)
      return apiError('invalid_logo', 422);
    final mime = payload['mime'] as String;
    final normalized = await Isolate.run(() => normalizeLogo(bytes, mime));
    if (normalized == null) return apiError('invalid_logo', 422);
    return appActionResult(
      await store.savePartnerLogo(user.id, payload['id'] as String, normalized),
    );
  }
  final supported =
      resource == 'me' &&
          (id == 'name' ||
              id == 'password' ||
              id == 'sessions' && action == 'revoke') ||
      resource == 'groups' &&
          (id == 'edit' || id == 'delete') &&
          action == null ||
      resource == 'schools' &&
          (id == 'apply' ||
              id == 'manage' ||
              id == 'membership' ||
              id == 'classes' && action == 'manage') ||
      resource == 'providers' &&
          (id == 'apply' ||
              id == 'rooms' &&
                  {
                    'create',
                    'rename',
                    'deactivate',
                    'availability',
                  }.contains(action)) ||
      resource == 'admin' &&
          (id == 'manage' ||
              id == 'review' ||
              id == 'partners' && action == 'manage');
  if (!supported) return null;
  if (resource == 'admin' && !user.isAdmin) return apiError('not_found', 404);
  Object? payload;
  try {
    payload = await boundedJson(request, 16384);
  } catch (_) {
    return apiError('invalid_request', 422);
  }
  final fields = apiFields(payload);
  if (fields == null) return apiError('invalid_request', 422);
  if (resource == 'schools' &&
      id == 'membership' &&
      fields['intent'] != 'join' &&
      fields['intent'] != 'leave') {
    return apiError('invalid_request', 422);
  }
  if (resource == 'me' && id == 'sessions' && action == 'revoke') {
    if (sessionId == null ||
        fields['id'] == null ||
        !validUuid(fields['id']!)) {
      return apiError('invalid_request', 422);
    }
    await store.revokeDevice(user.id, sessionId, fields['id']!);
    return (status: 204, body: null);
  }
  final result = switch ((resource, id, action)) {
    ('me', 'name', null) => await store.changeDisplayName(
      user.id,
      fields['name'] ?? '',
    ),
    ('me', 'password', null) => await store.changePassword(
      user.id,
      sessionId,
      fields['current'] ?? '',
      fields['next'] ?? '',
    ),
    ('groups', 'edit', null) => await store.editGroup(user.id, fields),
    ('groups', 'delete', null) => await store.deleteGroup(
      user.id,
      fields['id'] ?? '',
    ),
    ('schools', 'apply', null) => await store.submitSchoolApplication(
      user.id,
      fields,
    ),
    ('schools', 'manage', null) => await store.manageSchool(user.id, fields),
    ('schools', 'membership', null) => await store.changeSchoolGroupMembership(
      user.id,
      fields['schoolId'] ?? '',
      fields['groupId'] ?? '',
      fields['intent'] == 'join',
    ),
    ('schools', 'classes', 'manage') => await store.manageClass(
      user.id,
      fields,
      allowNewAccounts,
    ),
    ('providers', 'apply', null) => await store.submitPartnerApplication(
      user.id,
      fields,
    ),
    ('providers', 'rooms', 'create') => await store.createRoom(user, fields),
    ('providers', 'rooms', 'rename') => await store.renameRoom(
      user,
      fields['id'] ?? '',
      fields['name'] ?? '',
    ),
    ('providers', 'rooms', 'deactivate') => await store.deactivateRoom(
      user,
      fields['roomId'] ?? '',
    ),
    ('providers', 'rooms', 'availability') => await store.addAvailability(
      user,
      fields,
    ),
    ('admin', 'manage', null) => await store.administer(user.id, fields),
    ('admin', 'review', null) =>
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
          : 'invalid',
    ('admin', 'partners', 'manage') => await store.managePartnerProfile(
      user.id,
      fields,
    ),
    _ => 'invalid',
  };
  return appActionResult(result);
}
