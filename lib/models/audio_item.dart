class AudioItem {
  final String id;
  final String title;
  final String subtitle;
  final String uri;
  final bool isStream;
  final String? preferredSkinId;

  const AudioItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.uri,
    required this.isStream,
    this.preferredSkinId,
  });

  AudioItem copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? uri,
    bool? isStream,
    String? preferredSkinId,
  }) {
    return AudioItem(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      uri: uri ?? this.uri,
      isStream: isStream ?? this.isStream,
      preferredSkinId: preferredSkinId ?? this.preferredSkinId,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'uri': uri,
        'isStream': isStream,
        'preferredSkinId': preferredSkinId,
      };

  factory AudioItem.fromJson(Map<String, dynamic> json) {
    return AudioItem(
      id: json['id'] as String? ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? 'Pista sin título',
      subtitle: json['subtitle'] as String? ?? '',
      uri: json['uri'] as String? ?? '',
      isStream: json['isStream'] as bool? ?? false,
      preferredSkinId: json['preferredSkinId'] as String?,
    );
  }

  static const List<AudioItem> defaultStations = [
    AudioItem(
      id: 'somafm_groovesalad',
      title: 'SomaFM Groove Salad',
      subtitle: 'Ambient / Downtempo · San Francisco',
      uri: 'https://ice2.somafm.com/groovesalad-128-mp3',
      isStream: true,
      preferredSkinId: 'tdk_classic',
    ),
    AudioItem(
      id: 'nightride_synthwave',
      title: 'Nightride FM',
      subtitle: 'Synthwave / Outrun · 80s Retro',
      uri: 'https://stream.nightride.fm/nightride.mp3',
      isStream: true,
      preferredSkinId: 'synthwave_neon',
    ),
    AudioItem(
      id: 'somafm_spacestation',
      title: 'SomaFM Space Station',
      subtitle: 'Spaced-out Electronica · Ambient',
      uri: 'https://ice2.somafm.com/spacestation-128-mp3',
      isStream: true,
      preferredSkinId: 'clear_smoke',
    ),
    AudioItem(
      id: 'somafm_lush',
      title: 'SomaFM Lush',
      subtitle: 'Mellow Vocals & Dream Pop',
      uri: 'https://ice2.somafm.com/lush-128-mp3',
      isStream: true,
      preferredSkinId: 'maxell_chrome',
    ),
    AudioItem(
      id: 'somafm_defcon',
      title: 'SomaFM DEF CON Radio',
      subtitle: 'Electronic / Cyberpunk Beats',
      uri: 'https://ice2.somafm.com/defcon-128-mp3',
      isStream: true,
      preferredSkinId: 'synthwave_neon',
    ),
    AudioItem(
      id: 'radioparadise_mellow',
      title: 'Radio Paradise Mellow',
      subtitle: 'Eclectic Rock / Acoustic / Soul',
      uri: 'https://stream.radioparadise.com/mellow-128',
      isStream: true,
      preferredSkinId: 'tdk_classic',
    ),
  ];
}
