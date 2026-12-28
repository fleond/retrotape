class AudioItem {
  final String id;
  final String title;
  final String subtitle;
  final String uri;
  final bool isStream;
  final String? preferredSkinId;
  final String artist;
  final String album;
  final String folder;
  final String genre;
  final int? trackNumber;
  final int? year;
  final int? durationMs;
  final String? coverArtPath;

  const AudioItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.uri,
    required this.isStream,
    this.preferredSkinId,
    this.artist = '',
    this.album = '',
    this.folder = '',
    this.genre = 'General',
    this.trackNumber,
    this.year,
    this.durationMs,
    this.coverArtPath,
  });

  /// Prefers real ID3/FLAC album tag when present, falling back to folder name.
  String get displayAlbum => album.isNotEmpty ? album : folder;

  String get formattedDuration {
    final ms = durationMs;
    if (ms == null || ms <= 0) return '';
    final totalSec = ms ~/ 1000;
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  AudioItem copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? uri,
    bool? isStream,
    String? preferredSkinId,
    String? artist,
    String? album,
    String? folder,
    String? genre,
    int? trackNumber,
    int? year,
    int? durationMs,
    String? coverArtPath,
  }) {
    return AudioItem(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      uri: uri ?? this.uri,
      isStream: isStream ?? this.isStream,
      preferredSkinId: preferredSkinId ?? this.preferredSkinId,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      folder: folder ?? this.folder,
      genre: genre ?? this.genre,
      trackNumber: trackNumber ?? this.trackNumber,
      year: year ?? this.year,
      durationMs: durationMs ?? this.durationMs,
      coverArtPath: coverArtPath ?? this.coverArtPath,
    );
  }

  /// Suggested search query for synchronized lyrics lookup.
  String get lyricsSearchQuery {
    if (artist.isNotEmpty) {
      return '$artist $title'.trim();
    }
    return title.trim();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'uri': uri,
        'isStream': isStream,
        'preferredSkinId': preferredSkinId,
        'artist': artist,
        'album': album,
        'folder': folder,
        'genre': genre,
        'trackNumber': trackNumber,
        'year': year,
        'durationMs': durationMs,
        'coverArtPath': coverArtPath,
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
      artist: json['artist'] as String? ?? '',
      album: json['album'] as String? ?? '',
      folder: json['folder'] as String? ?? '',
      genre: json['genre'] as String? ?? 'General',
      trackNumber: (json['trackNumber'] as num?)?.toInt(),
      year: (json['year'] as num?)?.toInt(),
      durationMs: (json['durationMs'] as num?)?.toInt(),
      coverArtPath: json['coverArtPath'] as String?,
    );
  }

  static const List<String> radioGenres = [
    'Todas',
    'Metal',
    'Rock',
    'Synth',
    'Chill',
  ];

  static const List<AudioItem> defaultStations = [
    // METAL
    AudioItem(
      id: 'somafm_metal_detector',
      title: 'SomaFM Metal Detector',
      subtitle: 'Heavy, Thrash, Doom & Prog Metal',
      uri: 'https://ice6.somafm.com/metal-128-mp3',
      isStream: true,
      preferredSkinId: 'maxell_chrome',
      genre: 'Metal',
    ),
    AudioItem(
      id: 'rockantenne_heavy_metal',
      title: 'ROCK ANTENNE Heavy Metal',
      subtitle: 'Heavy Metal 24/7 · Non-Stop',
      uri: 'https://stream.rockantenne.de/heavy-metal/stream/mp3',
      isStream: true,
      preferredSkinId: 'maxell_chrome',
      genre: 'Metal',
    ),
    AudioItem(
      id: 'radiobob_metal',
      title: 'RADIO BOB! Metal',
      subtitle: 'Pure Heavy, Thrash & Power Metal',
      uri: 'http://streams.radiobob.de/bob-metal/mp3-192/mediaplayer',
      isStream: true,
      preferredSkinId: 'tdk_classic',
      genre: 'Metal',
    ),
    AudioItem(
      id: 'radiobob_hartesaite',
      title: 'RADIO BOB! Harte Saite',
      subtitle: 'Hard Rock & Modern Metal',
      uri: 'http://streams.radiobob.de/bob-hartesaite/mp3-192/mediaplayer',
      isStream: true,
      preferredSkinId: 'maxell_chrome',
      genre: 'Metal',
    ),
    AudioItem(
      id: 'radiobob_symphonic_metal',
      title: 'RADIO BOB! Symphonic Metal',
      subtitle: 'Symphonic, Gothic & Melodic Metal',
      uri: 'http://streams.radiobob.de/bob-symphonicmetal/mp3-192/mediaplayer',
      isStream: true,
      preferredSkinId: 'synthwave_neon',
      genre: 'Metal',
    ),

    // ROCK
    AudioItem(
      id: 'rockantenne_hard_rock',
      title: 'ROCK ANTENNE Hard Rock',
      subtitle: 'Hard Rock Classics & Anthems',
      uri: 'https://stream.rockantenne.de/rock-antenne-hard-rock/stream/mp3',
      isStream: true,
      preferredSkinId: 'tdk_classic',
      genre: 'Rock',
    ),
    AudioItem(
      id: 'rockantenne_classic_perlen',
      title: 'ROCK ANTENNE Classic Perlen',
      subtitle: 'Classic Rock · 70s & 80s Legends',
      uri: 'https://stream.rockantenne.de/classic-perlen/stream/mp3',
      isStream: true,
      preferredSkinId: 'tdk_classic',
      genre: 'Rock',
    ),
    AudioItem(
      id: 'radiobob_classic_rock',
      title: 'RADIO BOB! Classic Rock',
      subtitle: 'Classic Rock & Guitar Anthems',
      uri: 'http://streams.radiobob.de/bob-classicrock/mp3-128/mediaplayer',
      isStream: true,
      preferredSkinId: 'tdk_classic',
      genre: 'Rock',
    ),
    AudioItem(
      id: 'radioparadise_rock',
      title: 'Radio Paradise Rock Mix',
      subtitle: 'Eclectic & Classic Rock Mix',
      uri: 'https://stream.radioparadise.com/rock-128',
      isStream: true,
      preferredSkinId: 'clear_smoke',
      genre: 'Rock',
    ),
    AudioItem(
      id: 'somafm_seventies',
      title: 'SomaFM Left Coast 70s',
      subtitle: '70s Classic Rock & Album Cuts',
      uri: 'https://ice2.somafm.com/seventies-128-mp3',
      isStream: true,
      preferredSkinId: 'tdk_classic',
      genre: 'Rock',
    ),

    // SYNTH / ELECTRONIC
    AudioItem(
      id: 'nightride_synthwave',
      title: 'Nightride FM',
      subtitle: 'Synthwave / Outrun · 80s Retro',
      uri: 'https://stream.nightride.fm/nightride.mp3',
      isStream: true,
      preferredSkinId: 'synthwave_neon',
      genre: 'Synth',
    ),
    AudioItem(
      id: 'somafm_defcon',
      title: 'SomaFM DEF CON Radio',
      subtitle: 'Electronic / Cyberpunk Beats',
      uri: 'https://ice2.somafm.com/defcon-128-mp3',
      isStream: true,
      preferredSkinId: 'synthwave_neon',
      genre: 'Synth',
    ),

    // CHILL / AMBIENT
    AudioItem(
      id: 'somafm_groovesalad',
      title: 'SomaFM Groove Salad',
      subtitle: 'Ambient / Downtempo · San Francisco',
      uri: 'https://ice2.somafm.com/groovesalad-128-mp3',
      isStream: true,
      preferredSkinId: 'clear_smoke',
      genre: 'Chill',
    ),
    AudioItem(
      id: 'somafm_spacestation',
      title: 'SomaFM Space Station',
      subtitle: 'Spaced-out Electronica · Ambient',
      uri: 'https://ice2.somafm.com/spacestation-128-mp3',
      isStream: true,
      preferredSkinId: 'clear_smoke',
      genre: 'Chill',
    ),
    AudioItem(
      id: 'somafm_lush',
      title: 'SomaFM Lush',
      subtitle: 'Mellow Vocals & Dream Pop',
      uri: 'https://ice2.somafm.com/lush-128-mp3',
      isStream: true,
      preferredSkinId: 'maxell_chrome',
      genre: 'Chill',
    ),
    AudioItem(
      id: 'radioparadise_mellow',
      title: 'Radio Paradise Mellow',
      subtitle: 'Acoustic, Folk & Soft Rock',
      uri: 'https://stream.radioparadise.com/mellow-128',
      isStream: true,
      preferredSkinId: 'tdk_classic',
      genre: 'Chill',
    ),
  ];
}
