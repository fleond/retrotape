enum LyricsTranslationMode {
  off,
  bilingual,
  spanishOnly,
}

class LyricLine {
  final Duration timestamp;
  final String text;

  const LyricLine({
    required this.timestamp,
    required this.text,
  });

  Map<String, dynamic> toJson() => {
        'ms': timestamp.inMilliseconds,
        'text': text,
      };

  factory LyricLine.fromJson(Map<String, dynamic> json) => LyricLine(
        timestamp: Duration(milliseconds: (json['ms'] as num?)?.toInt() ?? 0),
        text: json['text'] as String? ?? '',
      );
}

class LyricsData {
  final int? id;
  final String trackName;
  final String artistName;
  final String albumName;
  final double? durationSeconds;
  final String plainLyrics;
  final String rawSyncedLyrics;
  final List<LyricLine> syncedLines;
  final String source;
  final String translatedTitle;
  final String translatedPlainLyrics;
  final List<String> translatedSyncedLines;

  const LyricsData({
    this.id,
    required this.trackName,
    required this.artistName,
    this.albumName = '',
    this.durationSeconds,
    this.plainLyrics = '',
    this.rawSyncedLyrics = '',
    this.syncedLines = const [],
    this.source = 'LRCLIB',
    this.translatedTitle = '',
    this.translatedPlainLyrics = '',
    this.translatedSyncedLines = const [],
  });

  bool get hasSynced => syncedLines.isNotEmpty;
  bool get hasPlain => plainLyrics.trim().isNotEmpty;
  bool get isEmpty => !hasSynced && !hasPlain;

  bool get hasTranslation =>
      translatedSyncedLines.any((l) => l.trim().isNotEmpty) ||
      translatedPlainLyrics.trim().isNotEmpty;

  String? translatedLineAt(int index) {
    if (index < 0 || index >= translatedSyncedLines.length) return null;
    final es = translatedSyncedLines[index].trim();
    if (es.isEmpty || es == '♪') return null;
    return es;
  }

  LyricsData copyWith({
    int? id,
    String? trackName,
    String? artistName,
    String? albumName,
    double? durationSeconds,
    String? plainLyrics,
    String? rawSyncedLyrics,
    List<LyricLine>? syncedLines,
    String? source,
    String? translatedTitle,
    String? translatedPlainLyrics,
    List<String>? translatedSyncedLines,
  }) {
    return LyricsData(
      id: id ?? this.id,
      trackName: trackName ?? this.trackName,
      artistName: artistName ?? this.artistName,
      albumName: albumName ?? this.albumName,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      plainLyrics: plainLyrics ?? this.plainLyrics,
      rawSyncedLyrics: rawSyncedLyrics ?? this.rawSyncedLyrics,
      syncedLines: syncedLines ?? this.syncedLines,
      source: source ?? this.source,
      translatedTitle: translatedTitle ?? this.translatedTitle,
      translatedPlainLyrics:
          translatedPlainLyrics ?? this.translatedPlainLyrics,
      translatedSyncedLines:
          translatedSyncedLines ?? this.translatedSyncedLines,
    );
  }

  /// Finds the active synced lyric index for [position] (with optional [offset]).
  int activeIndexAt(Duration position, {Duration offset = Duration.zero}) {
    if (syncedLines.isEmpty) return -1;
    final adjustedMs = position.inMilliseconds + offset.inMilliseconds;
    int low = 0;
    int high = syncedLines.length - 1;
    int match = -1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (syncedLines[mid].timestamp.inMilliseconds <= adjustedMs) {
        match = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return match;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'trackName': trackName,
        'artistName': artistName,
        'albumName': albumName,
        'durationSeconds': durationSeconds,
        'plainLyrics': plainLyrics,
        'rawSyncedLyrics': rawSyncedLyrics,
        'source': source,
        'translatedTitle': translatedTitle,
        'translatedPlainLyrics': translatedPlainLyrics,
        'translatedSyncedLines': translatedSyncedLines,
      };

  factory LyricsData.fromJson(Map<String, dynamic> json) {
    final rawSynced = (json['rawSyncedLyrics'] as String?) ??
        (json['syncedLyrics'] as String?) ??
        '';
    final plain = (json['plainLyrics'] as String?) ?? '';
    final rawTranslatedLines = json['translatedSyncedLines'];
    final parsedTranslated = rawTranslatedLines is List
        ? rawTranslatedLines.map((e) => (e ?? '').toString()).toList()
        : const <String>[];
    return LyricsData(
      id: (json['id'] as num?)?.toInt(),
      trackName: (json['trackName'] as String?) ??
          (json['name'] as String?) ??
          'Sin título',
      artistName: (json['artistName'] as String?) ?? '',
      albumName: (json['albumName'] as String?) ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble() ??
          (json['durationSeconds'] as num?)?.toDouble(),
      plainLyrics: plain,
      rawSyncedLyrics: rawSynced,
      syncedLines: parseLrc(rawSynced),
      source: (json['source'] as String?) ?? 'LRCLIB',
      translatedTitle: (json['translatedTitle'] as String?) ?? '',
      translatedPlainLyrics: (json['translatedPlainLyrics'] as String?) ?? '',
      translatedSyncedLines: parsedTranslated,
    );
  }

  /// Parses standard LRC format supporting [mm:ss.xx], [mm:ss.xxx], and multi-tag lines.
  static List<LyricLine> parseLrc(String rawLrc) {
    if (rawLrc.trim().isEmpty) return const [];
    final tagRegex = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
    final lines = <LyricLine>[];

    for (final rawLine in rawLrc.split(RegExp(r'\r?\n'))) {
      final matches = tagRegex.allMatches(rawLine).toList();
      if (matches.isEmpty) continue;
      final text = rawLine.replaceAll(tagRegex, '').trim();
      for (final m in matches) {
        final mins = int.tryParse(m.group(1) ?? '0') ?? 0;
        final secs = int.tryParse(m.group(2) ?? '0') ?? 0;
        final fracStr = m.group(3) ?? '0';
        final millis = switch (fracStr.length) {
          1 => (int.tryParse(fracStr) ?? 0) * 100,
          2 => (int.tryParse(fracStr) ?? 0) * 10,
          _ => int.tryParse(fracStr.substring(0, 3)) ?? 0,
        };
        lines.add(
          LyricLine(
            timestamp: Duration(
              minutes: mins,
              seconds: secs,
              milliseconds: millis,
            ),
            text: text.isEmpty ? '♪' : text,
          ),
        );
      }
    }

    lines.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return lines;
  }
}
