import 'package:audio_service/audio_service.dart';
import '../models/audio_item.dart';
import 'storage_service.dart';

class RetroTapeAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  static const _folderLibrary = 'retrotape_folder_library';
  static const _folderMetal = 'retrotape_folder_metal';
  static const _folderRock = 'retrotape_folder_rock';
  static const _folderAllRadios = 'retrotape_folder_radios';

  Future<void> Function()? onPlayRequested;
  Future<void> Function()? onPauseRequested;
  Future<void> Function()? onStopRequested;
  Future<void> Function()? onSkipNextRequested;
  Future<void> Function()? onSkipPrevRequested;
  Future<void> Function(Duration)? onSeekRequested;
  Future<void> Function(String mediaId)? onPlayMediaIdRequested;
  List<AudioItem> Function()? getLocalTracks;
  List<AudioItem> Function()? getRadioStations;

  final StorageService _fallbackStorage = StorageService();

  RetroTapeAudioHandler() {
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.stop,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        androidCompactActionIndices: const [0, 1, 3],
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
  }

  void syncNowPlaying({
    required AudioItem? item,
    required bool isPlaying,
    required bool isBuffering,
    required Duration position,
    required Duration duration,
  }) {
    if (item != null) {
      final current = MediaItem(
        id: item.id,
        title: item.title,
        artist: item.artist.isNotEmpty
            ? item.artist
            : (item.isStream ? 'Radio ${item.genre}' : item.folder),
        album: item.isStream
            ? 'RetroTape Radio'
            : (item.folder.isEmpty ? 'RetroTape' : item.folder),
        duration: item.isStream
            ? null
            : (duration > Duration.zero ? duration : null),
        playable: true,
      );
      mediaItem.add(current);
      queue.add([current]);
    }

    final procState = isBuffering
        ? AudioProcessingState.buffering
        : (item == null
            ? AudioProcessingState.idle
            : AudioProcessingState.ready);

    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (isPlaying) MediaControl.pause else MediaControl.play,
          MediaControl.stop,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.stop,
          MediaAction.skipToNext,
          MediaAction.skipToPrevious,
        },
        androidCompactActionIndices: const [0, 1, 3],
        processingState: procState,
        playing: isPlaying,
        queueIndex: item != null ? 0 : null,
        updatePosition: position,
        bufferedPosition: position,
        speed: isPlaying ? 1.0 : 0.0,
      ),
    );
  }

  @override
  Future<void> play() async {
    await onPlayRequested?.call();
  }

  @override
  Future<void> pause() async {
    await onPauseRequested?.call();
  }

  @override
  Future<void> stop() async {
    await onStopRequested?.call();
    await super.stop();
  }

  @override
  Future<void> skipToNext() async {
    await onSkipNextRequested?.call();
  }

  @override
  Future<void> skipToPrevious() async {
    await onSkipPrevRequested?.call();
  }

  @override
  Future<void> seek(Duration position) async {
    await onSeekRequested?.call(position);
  }

  @override
  Future<void> playFromMediaId(
    String mediaId, [
    Map<String, dynamic>? extras,
  ]) async {
    await onPlayMediaIdRequested?.call(mediaId);
  }

  @override
  Future<List<MediaItem>> getChildren(
    String parentMediaId, [
    Map<String, dynamic>? options,
  ]) async {
    if (parentMediaId == AudioService.browsableRootId ||
        parentMediaId == AudioService.recentRootId) {
      return const [
        MediaItem(
          id: _folderLibrary,
          title: 'Biblioteca Local',
          playable: false,
        ),
        MediaItem(
          id: _folderMetal,
          title: 'Radios Metal',
          playable: false,
        ),
        MediaItem(
          id: _folderRock,
          title: 'Radios Rock',
          playable: false,
        ),
        MediaItem(
          id: _folderAllRadios,
          title: 'Todas las Emisoras',
          playable: false,
        ),
      ];
    }

    if (parentMediaId == _folderLibrary) {
      final tracks =
          getLocalTracks?.call() ?? await _fallbackStorage.loadLocalTracks();
      return tracks.take(150).map(_toMediaItem).toList();
    }

    final stations =
        getRadioStations?.call() ?? await _fallbackStorage.loadRadioStations();

    if (parentMediaId == _folderMetal) {
      return stations
          .where((s) => s.genre.toLowerCase() == 'metal')
          .map(_toMediaItem)
          .toList();
    }

    if (parentMediaId == _folderRock) {
      return stations
          .where((s) => s.genre.toLowerCase() == 'rock')
          .map(_toMediaItem)
          .toList();
    }

    if (parentMediaId == _folderAllRadios) {
      return stations.map(_toMediaItem).toList();
    }

    return const [];
  }

  MediaItem _toMediaItem(AudioItem item) {
    return MediaItem(
      id: item.id,
      title: item.title,
      artist: item.artist.isNotEmpty
          ? item.artist
          : (item.isStream ? item.subtitle : item.folder),
      album: item.isStream ? 'Radio ${item.genre}' : item.folder,
      playable: true,
    );
  }
}
