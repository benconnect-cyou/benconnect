import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../domain/study_room.dart';

class RoomsRepository {
  RoomsRepository(this._api);

  final ApiClient _api;

  Future<List<StudyRoom>> search(String query) async {
    final body = await _api.get<List<dynamic>>('/rooms', query: {'q': query});
    return body
        .whereType<Map>()
        .map((item) => StudyRoom.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }
}

final roomsRepositoryProvider = Provider<RoomsRepository>(
  (ref) => RoomsRepository(ref.watch(apiClientProvider)),
);
