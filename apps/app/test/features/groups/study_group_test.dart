import 'package:benconnect_app/features/groups/domain/study_group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a group from the API and marks full groups', () {
    final group = StudyGroup.fromJson({
      'id': '6f1c2d3e-0000-4000-8000-000000000001',
      'name': 'Mathe 10',
      'description': 'Klausurvorbereitung',
      'subject': 'Mathematik',
      'members': 4,
      'capacity': 4,
      'joined': true,
    });

    expect(group.name, 'Mathe 10');
    expect(group.joined, isTrue);
    expect(group.isFull, isTrue);
  });

  test('groups without capacity are never full', () {
    final group = StudyGroup.fromJson({
      'id': 'x',
      'name': 'Offen',
      'members': 40,
      'capacity': null,
    });

    expect(group.isFull, isFalse);
    expect(group.joined, isFalse);
  });
}
