import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/group_invitation.dart';
import '../domain/group_message.dart';
import '../domain/study_group.dart';

class GroupsRepository {
  GroupsRepository(this._api);

  final ApiClient _api;

  Future<List<StudyGroup>> search(String query) async {
    final body = await _api.get<List<dynamic>>('/groups', query: {'q': query});
    return body
        .whereType<Map>()
        .map((item) => StudyGroup.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<void> create({
    required String name,
    required String description,
    required String subject,
    required int capacity,
  }) {
    return _api.postEmpty(
      '/groups',
      body: {
        'name': name.trim(),
        'description': description.trim(),
        'subject': subject.trim(),
        'capacity': capacity,
      },
    );
  }

  Future<void> join(String id) => _api.postEmpty('/groups/$id/join');

  Future<void> leave(String id) => _api.postEmpty('/groups/$id/leave');

  Future<void> delete(String id) => _api.postEmpty('/groups/$id/delete');

  Future<GroupMessagePage> messages(String id, {String? before}) async {
    final body = await _api.get<Map<String, dynamic>>(
      '/groups/$id/messages',
      query: before == null ? null : {'before': before},
    );
    final items = (body['messages'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((m) => GroupMessage.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    return GroupMessagePage(
      messages: items,
      nextBefore: body['nextBefore'] as String?,
    );
  }

  Future<List<GroupInvitation>> invitations() async {
    final body = await _api.get<List<dynamic>>('/group-invitations');
    return body
        .whereType<Map>()
        .map(
          (item) => GroupInvitation.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<void> respondToInvitation(String id, {required bool accept}) {
    final action = accept ? 'accept' : 'decline';
    return _api.postEmpty('/group-invitations/$id/$action');
  }

  Future<List<InviteCandidate>> inviteCandidates(
    String groupId,
    String query,
  ) async {
    final body = await _api.get<List<dynamic>>(
      '/groups/$groupId/invitations',
      query: {'q': query},
    );
    return body
        .whereType<Map>()
        .map(
          (item) => InviteCandidate.fromJson(Map<String, dynamic>.from(item)),
        )
        .toList();
  }

  Future<void> invite(String groupId, String userId) {
    return _api.postEmpty(
      '/groups/$groupId/invitations',
      body: {'userId': userId},
    );
  }

  /// Gibt den vollständigen Einladungslink zurück. Er wird nur einmal angezeigt.
  Future<String> createInviteLink(String groupId) async {
    final body = await _api.post<Map<String, dynamic>>(
      '/groups/$groupId/invite-links',
    );
    return body['url'] as String? ?? body['path'] as String;
  }

  Future<void> redeemInviteLink(String token) {
    return _api.postEmpty('/group-invite-links/redeem', body: {'token': token});
  }

  Future<GroupMessage> send(String id, String text) async {
    final body = await _api.post<Map<String, dynamic>>(
      '/groups/$id/messages',
      body: {'text': text.trim()},
    );
    return GroupMessage.fromJson(body);
  }
}

final groupsRepositoryProvider = Provider<GroupsRepository>(
  (ref) => GroupsRepository(ref.watch(apiClientProvider)),
);
