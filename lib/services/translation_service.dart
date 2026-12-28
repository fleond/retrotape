import 'dart:convert';
import 'dart:io';
import '../models/lyrics_model.dart';

/// Pure-Dart translation service (Android, Windows & Linux) that translates
/// synced LRC lines, plain lyrics, and track titles into Spanish while
/// preserving exact 1-to-1 line alignment and timestamps.
/// Uses Google Translate public `gtx` endpoint with automatic MyMemory fallback.
class TranslationService {
  static const int _maxChunkChars = 950;
  static const int _maxChunkLines = 18;

  /// Translates a short phrase or block of text to Spanish (`tl=es`).
  Future<String> translateTextToSpanish(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed == '♪' || trimmed == '♫') {
      return trimmed;
    }

    // 1. Primary: Google Translate public gtx endpoint (fast, auto-detects language)
    try {
      final res = await _translateWithGoogleGtx(trimmed);
      if (res != null && res.trim().isNotEmpty) {
        return res.trim();
      }
    } catch (_) {}

    // 2. Fallback: MyMemory open translation API
    try {
      final res = await _translateWithMyMemory(trimmed);
      if (res != null && res.trim().isNotEmpty) {
        return res.trim();
      }
    } catch (_) {}

    throw Exception('No se pudo conectar al servicio de traducción.');
  }

  /// Translates [lyrics] line-by-line to Spanish while keeping every LRC timestamp aligned.
  Future<LyricsData> translateLyricsToSpanish(LyricsData lyrics) async {
    String translatedTitle = lyrics.translatedTitle;
    if (translatedTitle.isEmpty && lyrics.trackName.trim().isNotEmpty) {
      try {
        translatedTitle = await translateTextToSpanish(lyrics.trackName);
      } catch (_) {}
    }

    if (lyrics.hasSynced) {
      final originals = lyrics.syncedLines.map((l) => l.text).toList();
      final translatedLines = await _translateLineList(originals);
      return lyrics.copyWith(
        translatedTitle: translatedTitle,
        translatedSyncedLines: translatedLines,
      );
    }

    if (lyrics.hasPlain) {
      final rawLines = lyrics.plainLyrics.split(RegExp(r'\r?\n'));
      final translatedLines = await _translateLineList(rawLines);
      return lyrics.copyWith(
        translatedTitle: translatedTitle,
        translatedPlainLyrics: translatedLines.join('\n'),
      );
    }

    return lyrics.copyWith(translatedTitle: translatedTitle);
  }

  Future<List<String>> _translateLineList(List<String> lines) async {
    final output = List<String>.filled(lines.length, '');
    int i = 0;

    while (i < lines.length) {
      final chunkIndices = <int>[];
      final chunkTexts = <String>[];
      int charCount = 0;

      while (i < lines.length && chunkIndices.length < _maxChunkLines) {
        final raw = lines[i].trim();
        if (raw.isEmpty || raw == '♪' || raw == '♫') {
          output[i] = raw;
          i++;
          continue;
        }
        if (chunkTexts.isNotEmpty && charCount + raw.length + 2 > _maxChunkChars) {
          break;
        }
        chunkIndices.add(i);
        chunkTexts.add(raw);
        charCount += raw.length + 2;
        i++;
      }

      if (chunkTexts.isEmpty) continue;

      final joined = chunkTexts.join('\n');
      final translatedBlock = await translateTextToSpanish(joined);
      final aligned = alignTranslatedLines(chunkTexts, translatedBlock);

      for (int k = 0; k < chunkIndices.length; k++) {
        output[chunkIndices[k]] = aligned[k];
      }
    }

    return output;
  }

  /// Aligns a newline-separated translated block back to [originals] 1-to-1.
  static List<String> alignTranslatedLines(
    List<String> originals,
    String translatedBlock,
  ) {
    final rawSplit = translatedBlock
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    if (rawSplit.length == originals.length) {
      return rawSplit;
    }

    // Graceful alignment if translator merged/split an occasional newline
    final result = <String>[];
    for (int i = 0; i < originals.length; i++) {
      if (i < rawSplit.length) {
        result.add(rawSplit[i]);
      } else {
        result.add(originals[i]);
      }
    }
    return result;
  }

  Future<String?> _translateWithGoogleGtx(String text) async {
    final uri = Uri.https(
      'translate.googleapis.com',
      '/translate_a/single',
      {
        'client': 'gtx',
        'sl': 'auto',
        'tl': 'es',
        'dt': 't',
        'q': text,
      },
    );
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(
        HttpHeaders.userAgentHeader,
        'RetroTape/2.2.0 (https://github.com/fleond/retrotape)',
      );
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');

      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != HttpStatus.ok) return null;

      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! List || decoded.isEmpty) return null;
      final segments = decoded[0];
      if (segments is! List) return null;

      final sb = StringBuffer();
      for (final seg in segments) {
        if (seg is List && seg.isNotEmpty && seg[0] is String) {
          sb.write(seg[0] as String);
        }
      }
      return sb.toString();
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> _translateWithMyMemory(String text) async {
    // MyMemory caps GET queries around ~500 chars; split cleanly if longer
    if (text.length > 480) {
      final lines = text.split('\n');
      final parts = <String>[];
      for (final line in lines) {
        final t = await _translateWithMyMemory(line);
        parts.add(t ?? line);
      }
      return parts.join('\n');
    }

    final uri = Uri.https(
      'api.mymemory.translated.net',
      '/get',
      {
        'q': text,
        'langpair': 'en|es',
      },
    );
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.getUrl(uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 10));
      if (res.statusCode != HttpStatus.ok) return null;
      final body = await res.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final data = decoded['responseData'];
        if (data is Map<String, dynamic>) {
          final translated = data['translatedText'] as String?;
          if (translated != null && translated.trim().isNotEmpty) {
            return translated;
          }
        }
      }
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
