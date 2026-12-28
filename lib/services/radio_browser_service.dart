import 'dart:convert';
import 'dart:io';

class RadioBrowserStation {
  final String stationUuid;
  final String name;
  final String streamUrl;
  final String country;
  final String tags;
  final String codec;
  final int bitrate;
  final int votes;

  const RadioBrowserStation({
    required this.stationUuid,
    required this.name,
    required this.streamUrl,
    required this.country,
    required this.tags,
    required this.codec,
    required this.bitrate,
    required this.votes,
  });

  String get inferredGenre {
    final lower = '$tags $name'.toLowerCase();
    if (lower.contains('metal') ||
        lower.contains('thrash') ||
        lower.contains('death') ||
        lower.contains('doom') ||
        lower.contains('hardcore')) {
      return 'Metal';
    }
    if (lower.contains('rock') ||
        lower.contains('punk') ||
        lower.contains('grunge') ||
        lower.contains('indie') ||
        lower.contains('classic')) {
      return 'Rock';
    }
    if (lower.contains('synth') ||
        lower.contains('80s') ||
        lower.contains('retro') ||
        lower.contains('wave') ||
        lower.contains('electro')) {
      return 'Synth';
    }
    return 'Chill';
  }

  String get subtitle {
    final parts = <String>[];
    if (country.isNotEmpty) parts.add(country);
    if (codec.isNotEmpty && bitrate > 0) {
      parts.add('$codec ${bitrate}kbps');
    } else if (codec.isNotEmpty) {
      parts.add(codec);
    }
    if (tags.isNotEmpty) {
      final shortTags = tags
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .take(2)
          .join(' · ');
      if (shortTags.isNotEmpty) parts.add(shortTags);
    }
    return parts.isEmpty ? 'Radio online' : parts.join(' · ');
  }

  factory RadioBrowserStation.fromJson(Map<String, dynamic> json) {
    final resolved = (json['url_resolved'] as String? ?? '').trim();
    final raw = (json['url'] as String? ?? '').trim();
    return RadioBrowserStation(
      stationUuid: (json['stationuuid'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? 'Emisora').trim(),
      streamUrl: resolved.isNotEmpty ? resolved : raw,
      country: (json['country'] as String? ?? '').trim(),
      tags: (json['tags'] as String? ?? '').trim(),
      codec: (json['codec'] as String? ?? '').trim().toUpperCase(),
      bitrate: (json['bitrate'] as num?)?.toInt() ?? 0,
      votes: (json['votes'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Pure-Dart client for the free, open-source Radio-Browser API (30,000+ global stations).
class RadioBrowserService {
  static const List<String> _mirrors = [
    'de1.api.radio-browser.info',
    'at1.api.radio-browser.info',
    'nl1.api.radio-browser.info',
  ];

  static const List<String> quickTags = [
    'rock',
    'metal',
    '80s',
    'classic rock',
    'synthwave',
    'jazz',
    'latin',
    'blues',
  ];

  Future<List<RadioBrowserStation>> searchStations({
    String query = '',
    String tag = '',
    String country = '',
    int limit = 30,
  }) async {
    final params = <String, String>{
      'hidebroken': 'true',
      'order': 'votes',
      'reverse': 'true',
      'limit': '$limit',
    };
    if (query.trim().isNotEmpty) {
      params['name'] = query.trim();
    }
    if (tag.trim().isNotEmpty) {
      params['tag'] = tag.trim().toLowerCase();
    }
    if (country.trim().isNotEmpty) {
      params['country'] = country.trim();
    }

    Object? lastError;
    for (final host in _mirrors) {
      final uri = Uri.https(host, '/json/stations/search', params);
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 8);
      try {
        final req = await client.getUrl(uri);
        req.headers.set(
          HttpHeaders.userAgentHeader,
          'RetroTape/2.0.0 (https://github.com/fleond/retrotape)',
        );
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');

        final res = await req.close().timeout(const Duration(seconds: 10));
        if (res.statusCode != HttpStatus.ok) {
          lastError = HttpException('HTTP ${res.statusCode}');
          continue;
        }
        final body = await res.transform(utf8.decoder).join();
        final decoded = jsonDecode(body);
        if (decoded is! List) return const [];

        final seen = <String>{};
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(RadioBrowserStation.fromJson)
            .where((s) =>
                s.name.isNotEmpty &&
                s.streamUrl.startsWith('http') &&
                seen.add(s.streamUrl))
            .toList();
      } catch (e) {
        lastError = e;
      } finally {
        client.close(force: true);
      }
    }

    throw Exception('No se pudo conectar a Radio-Browser: $lastError');
  }
}
