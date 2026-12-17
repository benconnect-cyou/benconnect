/// Eine Nachricht im Lerngruppenchat aus `GET /api/v1/groups/{id}/messages`.
class GroupMessage {
  const GroupMessage({
    required this.id,
    required this.text,
    required this.createdAt,
    required this.authorId,
    required this.authorName,
  });

  final String id;
  final String text;
  final DateTime createdAt;
  final String authorId;
  final String authorName;

  factory GroupMessage.fromJson(Map<String, dynamic> json) {
    final author = Map<String, dynamic>.from(json['author'] as Map);
    return GroupMessage(
      id: json['id'] as String,
      text: json['text'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      authorId: author['id'] as String,
      authorName: author['name'] as String,
    );
  }
}

/// Eine Seite des Chatverlaufs. `nextBefore` ist null, wenn es keine ältere Seite gibt.
class GroupMessagePage {
  const GroupMessagePage({required this.messages, this.nextBefore});

  final List<GroupMessage> messages;
  final String? nextBefore;
}
