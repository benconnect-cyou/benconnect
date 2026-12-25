import 'package:benconnect_app/features/groups/domain/group_invitation.dart';
import 'package:benconnect_app/features/groups/domain/study_group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const token = 'C7ZxKXnK09-JO6VcNYJOa1lcvbkh8D1XEV5bio4rCoo';

  test('reads the token from a full invitation link', () {
    expect(
      inviteTokenFromLink(
        'https://benconnect.cyou/dashboard/groups/join/$token',
      ),
      token,
    );
  });

  test('accepts a bare token and trims whitespace', () {
    expect(inviteTokenFromLink('  $token  '), token);
  });

  test('rejects input that is not a 43 character token', () {
    expect(inviteTokenFromLink('https://example.org/join/abc'), isNull);
    expect(inviteTokenFromLink(''), isNull);
  });

  test('parses an invitation from the API', () {
    final invitation = GroupInvitation.fromJson({
      'id': 'inv-1',
      'groupId': 'group-1',
      'groupName': 'Mathe 10',
      'subject': 'Mathematik',
      'inviterName': 'Lea',
      'createdAt': '2026-12-17T19:25:24.233Z',
    });

    expect(invitation.groupName, 'Mathe 10');
    expect(invitation.inviterName, 'Lea');
  });

  test('parses an invite candidate and its invited flag', () {
    final candidate = InviteCandidate.fromJson({
      'id': 'user-2',
      'name': 'Ben',
      'invited': true,
    });

    expect(candidate.name, 'Ben');
    expect(candidate.invited, isTrue);
  });

  test('marks only owned groups as owner', () {
    final owned = StudyGroup.fromJson({
      'id': 'g1',
      'name': 'Owned',
      'members': 1,
      'capacity': 4,
      'owner': true,
      'joined': true,
    });
    final joined = StudyGroup.fromJson({
      'id': 'g2',
      'name': 'Joined',
      'members': 2,
      'capacity': 4,
      'joined': true,
    });

    expect(owned.owner, isTrue);
    expect(joined.owner, isFalse);
  });
}
