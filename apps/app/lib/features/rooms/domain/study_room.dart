/// Ein freigegebener Lernraum aus `GET /api/v1/rooms`.
class StudyRoom {
  const StudyRoom({
    required this.id,
    required this.name,
    required this.location,
    required this.capacity,
    required this.providerName,
    required this.nextSlots,
  });

  final String id;
  final String name;
  final String? location;
  final int? capacity;
  final String providerName;

  /// Die nächsten freien Zeitfenster (Start in lokaler Zeit).
  final List<DateTime> nextSlots;

  factory StudyRoom.fromJson(Map<String, dynamic> json) {
    final provider = json['provider'];
    final availability = json['availability'];
    return StudyRoom(
      id: json['id'] as String,
      name: json['name'] as String,
      location: json['location'] as String?,
      capacity: (json['capacity'] as num?)?.toInt(),
      providerName: provider is Map ? (provider['name'] as String? ?? '') : '',
      nextSlots: availability is List
          ? availability
                .whereType<Map>()
                .map(
                  (slot) => DateTime.tryParse(slot['start'] as String? ?? ''),
                )
                .whereType<DateTime>()
                .map((time) => time.toLocal())
                .take(3)
                .toList()
          : const [],
    );
  }
}
