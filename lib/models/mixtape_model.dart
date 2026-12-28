/// A customizable retro cassette Mixtape with dedicated Side A and Side B track lists
/// and an assigned cassette skin.
class Mixtape {
  final String id;
  final String name;
  final String skinId;
  final List<String> sideATrackIds;
  final List<String> sideBTrackIds;
  final DateTime createdAt;

  const Mixtape({
    required this.id,
    required this.name,
    required this.skinId,
    this.sideATrackIds = const [],
    this.sideBTrackIds = const [],
    required this.createdAt,
  });

  List<String> trackIdsForSide(bool isSideB) =>
      isSideB ? sideBTrackIds : sideATrackIds;

  List<String> get allTrackIds => [...sideATrackIds, ...sideBTrackIds];

  int get totalTrackCount => sideATrackIds.length + sideBTrackIds.length;

  Mixtape copyWith({
    String? id,
    String? name,
    String? skinId,
    List<String>? sideATrackIds,
    List<String>? sideBTrackIds,
    DateTime? createdAt,
  }) {
    return Mixtape(
      id: id ?? this.id,
      name: name ?? this.name,
      skinId: skinId ?? this.skinId,
      sideATrackIds: sideATrackIds ?? List<String>.from(this.sideATrackIds),
      sideBTrackIds: sideBTrackIds ?? List<String>.from(this.sideBTrackIds),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'skinId': skinId,
        'sideATrackIds': sideATrackIds,
        'sideBTrackIds': sideBTrackIds,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Mixtape.fromJson(Map<String, dynamic> json) {
    List<String> parseIds(dynamic raw) {
      if (raw is! List) return const [];
      return raw.whereType<String>().where((s) => s.isNotEmpty).toList();
    }

    return Mixtape(
      id: json['id'] as String? ??
          'mix_${DateTime.now().microsecondsSinceEpoch}',
      name: (json['name'] as String? ?? 'Mi Mixtape').trim(),
      skinId: json['skinId'] as String? ?? 'maxell_xlii_86',
      sideATrackIds: parseIds(json['sideATrackIds']),
      sideBTrackIds: parseIds(json['sideBTrackIds']),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
