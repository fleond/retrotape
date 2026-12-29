import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/audio_item.dart';
import '../models/mixtape_model.dart';

/// Direct bridge to the native Android `RetroMediaService` (MediaSession +
/// Notification.MediaStyle + Lock Screen + Dynamic Island + Android Auto).
/// No-op on Windows, Linux, and widget tests.
class NativeMediaBridge {
  static const _channel = MethodChannel('com.fleond.retrotape/media');

  final bool _enabled;
  bool _hasStartedSession = false;

  Future<void> Function()? onPlay;
  Future<void> Function()? onPause;
  Future<void> Function()? onTogglePlayPause;
  Future<void> Function()? onStop;
  Future<void> Function()? onNext;
  Future<void> Function()? onPrev;
  Future<void> Function(Duration)? onSeek;
  Future<void> Function(String mediaId)? onPlayMediaId;
  Future<void> Function()? onToggleShuffle;
  Future<void> Function()? onDuck;
  Future<void> Function()? onUnduck;
  void Function(double left, double right)? onAudioLevel;

  NativeMediaBridge({bool enableNative = true})
      : _enabled = enableNative && !kIsWeb && Platform.isAndroid {
    if (_enabled) {
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onAudioLevel') {
      final args = call.arguments;
      if (args is Map) {
        final left = (args['left'] as num?)?.toDouble() ?? 0.0;
        final right = (args['right'] as num?)?.toDouble() ?? 0.0;
        onAudioLevel?.call(left.clamp(0.0, 1.0), right.clamp(0.0, 1.0));
      }
      return null;
    }
    if (call.method != 'onMediaAction') return null;
    final args = call.arguments;
    if (args is! Map) return null;
    final action = args['action'] as String?;
    switch (action) {
      case 'play':
        await onPlay?.call();
        break;
      case 'pause':
        await onPause?.call();
        break;
      case 'togglePlayPause':
        await onTogglePlayPause?.call();
        break;
      case 'stop':
        await onStop?.call();
        break;
      case 'next':
        await onNext?.call();
        break;
      case 'prev':
        await onPrev?.call();
        break;
      case 'seek':
        final ms = (args['seekMs'] as num?)?.toInt();
        if (ms != null) {
          await onSeek?.call(Duration(milliseconds: ms));
        }
        break;
      case 'playMediaId':
        final mediaId = args['mediaId'] as String?;
        if (mediaId != null && mediaId.isNotEmpty) {
          await onPlayMediaId?.call(mediaId);
        }
        break;
      case 'toggleShuffle':
        await onToggleShuffle?.call();
        break;
      case 'duck':
        await onDuck?.call();
        break;
      case 'unduck':
        await onUnduck?.call();
        break;
    }
    return null;
  }

  /// Whether native Android media/widget features are active on this platform.
  bool get isAndroidSupported => _enabled;

  /// Syncs playback metadata, live lyric line, cassette skin & state to the
  /// native Android MediaSession, Lock Screen Notification & Home Screen Widget.
  Future<String?> updatePlayback({
    required AudioItem item,
    required bool isPlaying,
    required bool isBuffering,
    required Duration position,
    required Duration duration,
    required int accentColorArgb,
    required int shellColorArgb,
    required int labelBgColorArgb,
    required int labelTextColorArgb,
    required String skinName,
    bool shuffleEnabled = false,
    String lyricLine = '',
    String? titleOverride,
    String? artistOverride,
  }) async {
    if (!_enabled) return null;
    if (!isPlaying && !isBuffering && !_hasStartedSession) {
      return null;
    }
    _hasStartedSession = true;

    try {
      await _channel.invokeMethod<bool>('updatePlayback', {
        'title': (titleOverride != null && titleOverride.isNotEmpty)
            ? titleOverride
            : item.title,
        'artist': (artistOverride != null && artistOverride.isNotEmpty)
            ? artistOverride
            : (item.artist.isNotEmpty
                ? item.artist
                : (item.isStream ? 'Radio ${item.genre}' : item.folder)),
        'album': item.isStream
            ? 'RetroTape Radio'
            : (item.displayAlbum.isEmpty ? 'RetroTape' : item.displayAlbum),
        'coverArtPath': item.coverArtPath ?? '',
        'lyricLine': lyricLine,
        'isPlaying': isPlaying,
        'isBuffering': isBuffering,
        'positionMs': position.inMilliseconds,
        'durationMs': duration.inMilliseconds,
        'isStream': item.isStream,
        'accentColor': accentColorArgb,
        'shellColor': shellColorArgb,
        'labelBgColor': labelBgColorArgb,
        'labelTextColor': labelTextColorArgb,
        'skinName': skinName,
        'shuffleEnabled': shuffleEnabled,
      });
      return null;
    } catch (e) {
      return 'MediaService: $e';
    }
  }

  /// Requests exclusive Android AudioFocus (AUDIOFOCUS_GAIN) so other music
  /// players (e.g. Spotify, YouTube Music in Android Auto) pause cleanly.
  Future<bool> requestAudioFocus() async {
    if (!_enabled) return true;
    try {
      final granted = await _channel.invokeMethod<bool>('requestAudioFocus');
      return granted ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Abandons Android AudioFocus when playback stops.
  Future<void> abandonAudioFocus() async {
    if (!_enabled) return;
    try {
      await _channel.invokeMethod<bool>('abandonAudioFocus');
    } catch (_) {}
  }

  /// Starts Android's native Visualizer session for real audio-reactive VU needles.
  /// Requests RECORD_AUDIO runtime permission cleanly when needed.
  Future<bool> startAudioVisualizer() async {
    if (!_enabled) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('startAudioVisualizer');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Stops Android's native Visualizer session to ensure 0% background CPU/battery use.
  Future<void> stopAudioVisualizer() async {
    if (!_enabled) return;
    try {
      await _channel.invokeMethod<bool>('stopAudioVisualizer');
    } catch (_) {}
  }

  /// Requests Android 8+ launcher to pin the Retro Cassette home screen widget.
  Future<bool> requestPinWidget() async {
    if (!_enabled) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('requestPinWidget');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Checks whether Android battery optimizations are already disabled for RetroTape.
  Future<bool> isIgnoringBatteryOptimizations() async {
    if (!_enabled) return true;
    try {
      final ignoring =
          await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return ignoring ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Opens the official Android system dialog to exempt RetroTape from OEM
  /// background battery killing so music never stops when screen is off.
  Future<bool> requestIgnoreBatteryOptimizations() async {
    if (!_enabled) return true;
    try {
      final ok = await _channel
          .invokeMethod<bool>('requestIgnoreBatteryOptimizations');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Stops and removes the native Android foreground notification & MediaSession.
  Future<void> stopPlayback() async {
    if (!_enabled || !_hasStartedSession) return;
    _hasStartedSession = false;
    try {
      await _channel.invokeMethod<bool>('stopPlayback');
    } catch (_) {}
  }

  /// Shares the library, favorites, mixtapes & radio list with `RetroMediaService` for Android Auto browsing.
  Future<void> syncCatalog({
    required List<AudioItem> localTracks,
    required List<AudioItem> radioStations,
    Set<String> favoriteIds = const {},
    List<Mixtape> mixtapes = const [],
  }) async {
    if (!_enabled) return;
    try {
      List<Map<String, dynamic>> serialize(List<AudioItem> list) => list
          .take(1000)
          .map((item) => {
                'id': item.id,
                'title': item.title,
                'artist': item.artist,
                'album': item.isStream ? item.subtitle : item.displayAlbum,
                'genre': item.genre,
                'uri': item.uri,
                'coverArtPath': item.coverArtPath ?? '',
                'isStream': item.isStream,
              })
          .toList();

      await _channel.invokeMethod<bool>('syncCatalog', {
        'localTracks': serialize(localTracks),
        'radioStations': serialize(radioStations),
        'favoriteIds': favoriteIds.toList(),
        'mixtapes': mixtapes.map((m) => m.toJson()).toList(),
      });
    } catch (_) {}
  }

  void dispose() {
    if (_enabled) {
      _channel.setMethodCallHandler(null);
    }
  }
}
