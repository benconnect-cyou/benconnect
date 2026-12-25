/// Eine Lerngruppe aus `GET /api/v1/groups`.
class StudyGroup {
  const StudyGroup({
    required this.id,
    required this.name,
    required this.subject,
    required this.members,
    required this.capacity,
    required this.joined,
    this.owner = false,
    this.description,
  });

  final String id;
  final String name;
  final String? description;
  final String? subject;
  final int members;
  final int? capacity;
  final bool joined;
  final bool owner;

  bool get isFull => capacity != null && members >= capacity!;

  factory StudyGroup.fromJson(Map<String, dynamic> json) {
    return StudyGroup(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      subject: json['subject'] as String?,
      members: (json['members'] as num?)?.toInt() ?? 0,
      capacity: (json['capacity'] as num?)?.toInt(),
      joined: json['joined'] as bool? ?? false,
      owner: json['owner'] == true,
    );
  }
}
