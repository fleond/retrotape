import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/audio_item.dart';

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

  NativeMediaBridge({bool enableNative = true})
      : _enabled = enableNative && !kIsWeb && Platform.isAndroid {
    if (_enabled) {
      _channel.setMethodCallHandler(_handleNativeCall);
    }
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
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
    }
    return null;
  }

  /// Syncs playback metadata & state to the native Android MediaSession & Notification.
  Future<String?> updatePlayback({
    required AudioItem item,
    required bool isPlaying,
    required bool isBuffering,
    required Duration position,
    required Duration duration,
    required int accentColorArgb,
  }) async {
    if (!_enabled) return null;
    if (!isPlaying && !isBuffering && !_hasStartedSession) {
      return null;
    }
    _hasStartedSession = true;

    try {
      await _channel.invokeMethod<bool>('updatePlayback', {
        'title': item.title,
        'artist': item.artist.isNotEmpty
            ? item.artist
            : (item.isStream ? 'Radio ${item.genre}' : item.folder),
        'album': item.isStream
            ? 'RetroTape Radio'
            : (item.folder.isEmpty ? 'RetroTape' : item.folder),
        'isPlaying': isPlaying,
        'isBuffering': isBuffering,
        'positionMs': position.inMilliseconds,
        'durationMs': duration.inMilliseconds,
        'isStream': item.isStream,
        'accentColor': accentColorArgb,
      });
      return null;
    } catch (e) {
      return 'MediaService: $e';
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

  /// Shares the library & radio list with `RetroMediaService` for Android Auto browsing.
  Future<void> syncCatalog({
    required List<AudioItem> localTracks,
    required List<AudioItem> radioStations,
  }) async {
    if (!_enabled) return;
    try {
      List<Map<String, dynamic>> serialize(List<AudioItem> list) => list
          .take(200)
          .map((item) => {
                'id': item.id,
                'title': item.title,
                'artist': item.artist,
                'album': item.isStream ? item.subtitle : item.folder,
                'genre': item.genre,
                'isStream': item.isStream,
              })
          .toList();

      await _channel.invokeMethod<bool>('syncCatalog', {
        'localTracks': serialize(localTracks),
        'radioStations': serialize(radioStations),
      });
    } catch (_) {}
  }

  void dispose() {
    if (_enabled) {
      _channel.setMethodCallHandler(null);
    }
  }
}
