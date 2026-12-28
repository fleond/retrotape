import 'dart:convert';
import 'dart:io';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_item.dart';
import '../models/lyrics_model.dart';

class SaveLyricsResult {
  final bool savedToCache;
  final String? savedSidecarPath;

  const SaveLyricsResult({
    required this.savedToCache,
    this.savedSidecarPath,
  });

  bool get savedAnywhere => savedToCache || savedSidecarPath != null;
}

class LyricsService {
  static const _kCachePrefix = 'retrotape_lyrics_cache_v1_';

  String _uriKey(String uri) =>
      '$_kCachePrefix${uri.replaceAll('\\', '/').toLowerCase().hashCode.abs()}';

  String _idKey(String id) => '$_kCachePrefix${id.hashCode.abs()}';

  /// Tries to load a local `.lrc` or `.txt` file sitting next to a local audio file.
  Future<LyricsData?> loadLocalSidecarLrc(AudioItem item) async {
    if (item.isStream || item.uri.isEmpty) return null;
    try {
      final dot = item.uri.lastIndexOf('.');
      if (dot <= 0) return null;
      final basePath = item.uri.substring(0, dot);

      final lrcFile = File('$basePath.lrc');
      if (await lrcFile.exists()) {
        final content = await lrcFile.readAsString(encoding: utf8);
        final parsed = LyricsData.parseLrc(content);
        if (parsed.isNotEmpty || content.trim().isNotEmpty) {
          return LyricsData(
            trackName: item.title,
            artistName: item.artist,
            albumName: item.folder,
            rawSyncedLyrics: parsed.isNotEmpty ? content : '',
            plainLyrics: parsed.isEmpty ? content : '',
            syncedLines: parsed,
            source: 'Archivo .LRC local',
          );
        }
      }

      final txtFile = File('$basePath.txt');
      if (await txtFile.exists()) {
        final content = await txtFile.readAsString(encoding: utf8);
        if (content.trim().isNotEmpty) {
          final parsed = LyricsData.parseLrc(content);
          return LyricsData(
            trackName: item.title,
            artistName: item.artist,
            albumName: item.folder,
            rawSyncedLyrics: parsed.isNotEmpty ? content : '',
            plainLyrics: parsed.isEmpty ? content : '',
            syncedLines: parsed,
            source: 'Archivo .TXT local',
          );
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Reads embedded ID3/Vorbis/MP4 lyrics (USLT/SYLT or LRC text) directly from a local audio file.
  Future<LyricsData?> loadEmbeddedLyrics(AudioItem item) async {
    if (item.isStream || item.uri.isEmpty) return null;
    try {
      final file = File(item.uri);
      if (!await file.exists()) return null;
      final meta = readMetadata(file, getImage: false);
      final raw = (meta.lyrics ?? '').trim();
      if (raw.isEmpty) return null;
      final parsed = LyricsData.parseLrc(raw);
      return LyricsData(
        trackName: item.title,
        artistName: item.artist,
        albumName: item.displayAlbum,
        rawSyncedLyrics: parsed.isNotEmpty ? raw : '',
        plainLyrics: parsed.isEmpty ? raw : '',
        syncedLines: parsed,
        source: 'Letra embebida (ID3/FLAC)',
      );
    } catch (_) {
      return null;
    }
  }

  /// Loads cached lyrics previously saved for [item] (matches by ID or file URI).
  Future<LyricsData?> loadCachedLyricsForItem(AudioItem item) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_idKey(item.id)) ??
          (item.uri.isNotEmpty ? prefs.getString(_uriKey(item.uri)) : null);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return LyricsData.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  /// Persists [lyrics] for [item] in local app storage AND writes a `.lrc` (or `.txt`)
  /// sidecar file next to the local audio file whenever writable.
  Future<SaveLyricsResult> saveLyricsForItem(
    AudioItem item,
    LyricsData lyrics,
  ) async {
    bool savedCache = false;
    String? sidecarPath;

    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(lyrics.toJson());
      await prefs.setString(_idKey(item.id), encoded);
      if (item.uri.isNotEmpty) {
        await prefs.setString(_uriKey(item.uri), encoded);
      }
      savedCache = true;
    } catch (_) {}

    if (!item.isStream && item.uri.isNotEmpty) {
      try {
        final dot = item.uri.lastIndexOf('.');
        if (dot > 0) {
          final basePath = item.uri.substring(0, dot);
          if (lyrics.rawSyncedLyrics.trim().isNotEmpty) {
            final lrcPath = '$basePath.lrc';
            await File(lrcPath)
                .writeAsString(lyrics.rawSyncedLyrics, encoding: utf8);
            sidecarPath = lrcPath;
          } else if (lyrics.plainLyrics.trim().isNotEmpty) {
            final txtPath = '$basePath.txt';
            await File(txtPath)
                .writeAsString(lyrics.plainLyrics, encoding: utf8);
            sidecarPath = txtPath;
          }
        }
      } catch (_) {
        // Sidecar file write is best-effort; app cache already persisted it.
      }
    }

    return SaveLyricsResult(
      savedToCache: savedCache,
      savedSidecarPath: sidecarPath,
    );
  }

  Future<void> clearCachedLyricsForItem(AudioItem item) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_idKey(item.id));
      if (item.uri.isNotEmpty) {
        await prefs.remove(_uriKey(item.uri));
      }
    } catch (_) {}
  }

  /// Searches LRCLIB public API for synchronized (LRC) and plain lyrics.
  Future<List<LyricsData>> searchOnline(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final uri = Uri.https('lrclib.net', '/api/search', {'q': trimmed});
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final request = await client.getUrl(uri);
      request.headers.set(
        HttpHeaders.userAgentHeader,
        'RetroTape/2.1.0 (https://github.com/fleond/retrotape)',
      );
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final response =
          await request.close().timeout(const Duration(seconds: 12));
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException('LRCLIB respondió con HTTP ${response.statusCode}');
      }

      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! List) return const [];

      final results = decoded
          .whereType<Map<String, dynamic>>()
          .map(LyricsData.fromJson)
          .where((l) => !l.isEmpty)
          .toList();

      results.sort((a, b) {
        if (a.hasSynced != b.hasSynced) {
          return a.hasSynced ? -1 : 1;
        }
        return 0;
      });
      return results;
    } finally {
      client.close(force: true);
    }
  }

  /// Checks whether [item] already has local sidecar, cached, or embedded lyrics.
  Future<bool> hasAnyOfflineLyrics(AudioItem item) async {
    if (await loadLocalSidecarLrc(item) != null) return true;
    if (await loadCachedLyricsForItem(item) != null) return true;
    if (await loadEmbeddedLyrics(item) != null) return true;
    return false;
  }

  /// Selects the best LRCLIB match for [item], strongly preferring synced LRC
  /// tracks whose duration closely matches the local audio file's duration.
  static LyricsData? pickBestMatchForItem(
    AudioItem item,
    List<LyricsData> candidates,
  ) {
    if (candidates.isEmpty) return null;
    final itemDurationSec =
        item.durationMs != null && item.durationMs! > 0
            ? item.durationMs! / 1000.0
            : null;
    final targetTitle = item.title.trim().toLowerCase();
    final targetArtist = item.artist.trim().toLowerCase();

    LyricsData? best;
    double bestScore = -1e9;

    for (final c in candidates) {
      double score = 0.0;
      if (c.hasSynced) score += 100.0;
      if (c.trackName.trim().toLowerCase() == targetTitle) {
        score += 35.0;
      } else if (c.trackName.toLowerCase().contains(targetTitle) ||
          targetTitle.contains(c.trackName.toLowerCase())) {
        score += 15.0;
      }
      if (targetArtist.isNotEmpty) {
        final candArtist = c.artistName.trim().toLowerCase();
        if (candArtist == targetArtist) {
          score += 30.0;
        } else if (candArtist.contains(targetArtist) ||
            targetArtist.contains(candArtist)) {
          score += 15.0;
        }
      }
      if (itemDurationSec != null &&
          c.durationSeconds != null &&
          c.durationSeconds! > 0) {
        final diff = (itemDurationSec - c.durationSeconds!).abs();
        if (diff <= 3.0) {
          score += 40.0;
        } else if (diff <= 8.0) {
          score += 20.0;
        } else if (diff > 25.0) {
          score -= 35.0;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = c;
      }
    }
    return best;
  }

  Future<LyricsData?> findBestOnlineMatch(AudioItem item) async {
    final query = item.lyricsSearchQuery.trim();
    if (query.isEmpty) return null;
    final candidates = await searchOnline(query);
    return pickBestMatchForItem(item, candidates);
  }
}
