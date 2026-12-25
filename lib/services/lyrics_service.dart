import 'dart:convert';
import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_item.dart';
import '../models/lyrics_model.dart';

class LyricsService {
  static const _kCachePrefix = 'retrotape_lyrics_cache_v1_';

  /// Tries to load a local `.lrc` file sitting next to a local audio file.
  Future<LyricsData?> loadLocalSidecarLrc(AudioItem item) async {
    if (item.isStream || item.uri.isEmpty) return null;
    try {
      final dot = item.uri.lastIndexOf('.');
      if (dot <= 0) return null;
      final lrcPath = '${item.uri.substring(0, dot)}.lrc';
      final file = File(lrcPath);
      if (!await file.exists()) return null;
      final content = await file.readAsString(encoding: utf8);
      final parsed = LyricsData.parseLrc(content);
      if (parsed.isEmpty && content.trim().isEmpty) return null;
      return LyricsData(
        trackName: item.title,
        artistName: item.artist,
        albumName: item.folder,
        rawSyncedLyrics: parsed.isNotEmpty ? content : '',
        plainLyrics: parsed.isEmpty ? content : '',
        syncedLines: parsed,
        source: 'Archivo .LRC local',
      );
    } catch (_) {
      return null;
    }
  }

  /// Loads cached lyrics previously saved for [trackKey].
  Future<LyricsData?> loadCachedLyrics(String trackKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_kCachePrefix${trackKey.hashCode.abs()}');
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return LyricsData.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  /// Saves [lyrics] in local cache and optionally writes a `.lrc` sidecar file
  /// next to a local audio file if synced lyrics are available.
  Future<void> saveLyricsForItem(AudioItem item, LyricsData lyrics) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_kCachePrefix${item.id.hashCode.abs()}',
        jsonEncode(lyrics.toJson()),
      );
    } catch (_) {}

    if (!item.isStream && lyrics.rawSyncedLyrics.trim().isNotEmpty) {
      try {
        final dot = item.uri.lastIndexOf('.');
        if (dot > 0) {
          final lrcFile = File('${item.uri.substring(0, dot)}.lrc');
          await lrcFile.writeAsString(lyrics.rawSyncedLyrics, encoding: utf8);
        }
      } catch (_) {
        // Writing sidecar .lrc is best-effort (cache already succeeded).
      }
    }
  }

  Future<void> clearCachedLyrics(String trackKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_kCachePrefix${trackKey.hashCode.abs()}');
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
        'RetroTape/1.1.0 (https://github.com/fleond/retrotape)',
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

      // Prioritize results that include synchronized timestamps!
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
}
