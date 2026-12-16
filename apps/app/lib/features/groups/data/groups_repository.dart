import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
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
}

final groupsRepositoryProvider = Provider<GroupsRepository>(
  (ref) => GroupsRepository(ref.watch(apiClientProvider)),
);
