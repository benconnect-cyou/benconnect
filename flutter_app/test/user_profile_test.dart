import 'package:flutter_test/flutter_test.dart';
import 'package:lerngruppen_finder/main.dart';

void main() {
  test('MongoDB account identifiers remain strings', () {
    final user = UserProfile.fromJson({
      'user_id': '6b1e5b1b1bb7b56b291ce7eb',
      'username': 'test-user',
      'role': 'user',
    });
    expect(user.userId, '6b1e5b1b1bb7b56b291ce7eb');
  });
}
