import 'package:test/test.dart';

import '../lib/group_invitations.dart';

void main() {
  test('invite tokens must be 43 base64url characters', () {
    expect(groupInviteTokenValid('A' * 43), isTrue);
    expect(groupInviteTokenValid('a-b_0' * 8 + 'cde'), isTrue);
    expect(groupInviteTokenValid('A' * 42), isFalse);
    expect(groupInviteTokenValid('A' * 44), isFalse);
    expect(groupInviteTokenValid('A' * 42 + '='), isFalse);
    expect(groupInviteTokenValid('A' * 42 + '+'), isFalse);
    expect(groupInviteTokenValid(' ${'A' * 42}'), isFalse);
  });

  test('invite digests are stable SHA-256 hex strings', () {
    final digest = groupInviteDigest('A' * 43);
    expect(digest, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(groupInviteDigest('A' * 43), digest);
    expect(groupInviteDigest('B' * 43), isNot(digest));
  });

  test('name search treats LIKE wildcards literally', () {
    expect(groupNameSearchPattern('Anna'), '%Anna%');
    expect(groupNameSearchPattern('100%_a\\b'), r'%100\%\_a\\b%');
  });
}
