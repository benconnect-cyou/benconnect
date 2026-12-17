final _inviteTokenPattern = RegExp(r'^[A-Za-z0-9_-]{43}$');

/// Holt den Token aus einem vollständigen Einladungslink oder akzeptiert den Token direkt.
String? inviteTokenFromLink(String input) {
  final last = input.trim().split('/').last;
  return _inviteTokenPattern.hasMatch(last) ? last : null;
}

/// Eine offene Einladung aus `GET /api/v1/group-invitations`.
class GroupInvitation {
  const GroupInvitation({
    required this.id,
    required this.groupName,
    required this.subject,
    required this.inviterName,
  });

  final String id;
  final String groupName;
  final String subject;
  final String inviterName;

  factory GroupInvitation.fromJson(Map<String, dynamic> json) {
    return GroupInvitation(
      id: json['id'] as String,
      groupName: json['groupName'] as String,
      subject: json['subject'] as String? ?? '',
      inviterName: json['inviterName'] as String? ?? '',
    );
  }
}

/// Ein einladbares Konto aus `GET /api/v1/groups/{id}/invitations`.
class InviteCandidate {
  const InviteCandidate({
    required this.id,
    required this.name,
    required this.invited,
  });

  final String id;
  final String name;
  final bool invited;

  factory InviteCandidate.fromJson(Map<String, dynamic> json) {
    return InviteCandidate(
      id: json['id'] as String,
      name: json['name'] as String,
      invited: json['invited'] as bool? ?? false,
    );
  }
}
