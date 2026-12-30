import 'dart:async';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import '../models/audio_item.dart';
import '../models/cassette_skin.dart';
import '../models/equalizer_model.dart';
import '../models/lyrics_model.dart';
import '../models/mixtape_model.dart';
import 'library_scanner.dart';
import 'lyrics_service.dart';
import 'permission_service.dart';
import 'radio_browser_service.dart';
import 'retro_audio_handler.dart';
import 'sfx_service.dart';
import 'storage_service.dart';
import 'translation_service.dart';

enum TapeTransportMode {
  stopped,
  playing,
  paused,
  fastForward,
  rewind,
}

class AudioController extends ChangeNotifier {
  final StorageService _storage;
  final SfxService _sfx;
  final LibraryScanner _scanner;
  final PermissionService _permissions;
  final LyricsService _lyricsService;
  final TranslationService _translationService;
  final NativeMediaBridge _mediaBridge;
  final bool _enableAudioEngine;
  Player? _player;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _burstTimer;
  Timer? _scrubTimer;
  Timer? _fadeInTimer;
  Timer? _sleepTimer;
  Duration? _sleepTimerRemaining;
  int? _selectedSleepMinutes;
  bool _stopAfterCurrentTrack = false;
  double _sleepFadeMultiplier = 1.0;

  // Gapless, smooth crossfade (0..8 s), continuous REW/FF hold & batch lyrics state
  bool _gaplessEnabled = true;
  int _crossfadeSeconds = 0;
  double _crossfadeMultiplier = 1.0;
  bool _crossfadeAdvanceTriggered = false;
  bool _isContinuousScrubbing = false;
  int _scrubStepCount = 0;

  bool _isBatchFetchingLyrics = false;
  bool _cancelBatchLyricsRequested = false;
  int _batchLyricsProcessed = 0;
  int _batchLyricsTotal = 0;
  int _batchLyricsSaved = 0;

  EqualizerSettings _equalizer = const EqualizerSettings();
  String _lastAppliedAf = '';
  bool _afBypassedForSession = false;
  String? _afRecoveryTrackUri;
  int _afRecoveryAttempts = 0;
  bool _ignoreShortAudio = true;
  bool _realAudioVu = false;
  bool _visualizerRunning = false;
  final ValueNotifier<(double, double)> liveAudioLevels =
      ValueNotifier<(double, double)>((0.0, 0.0));

  // Mixtapes (Side A / Side B), Favorites, Folder Context, Up-Next Queue & Live ICY Radio Metadata
  Set<String> _favoriteIds = {};
  List<Mixtape> _mixtapes = [];
  String? _activeMixtapeId;
  bool _playingFavoritesOnly = false;
  String? _activeFolderLabel;
  List<AudioItem> _activeFolderTracks = const [];
  final List<AudioItem> _upNextQueue = [];
  String _liveIcyTitle = '';

  DateTime _lastMediaSync = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastBgPositionCheck = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastUiPositionNotify = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastPositionSaved = DateTime.fromMillisecondsSinceEpoch(0);
  bool _ignoringBatteryOptimizations = true;
  Duration _pendingResumePosition = Duration.zero;
  Duration? _pendingSeekAfterOpen;
  String _lastSentLyricLine = '';
  bool _isAppInForeground = true;
  bool _isDucked = false;
  bool _disposed = false;
  bool _requestedNotificationPerm = false;

  List<AudioItem> _localTracks = [];
  List<String> _libraryFolders = [];
  List<AudioItem> _radioStations = List<AudioItem>.from(AudioItem.defaultStations);
  AudioItem? _currentItem;

  // Library scanning state
  bool _isScanningLibrary = false;
  int _scanFoundCount = 0;
  bool _needsAndroidFolderPermission = false;

  // Lyrics state
  LyricsData? _currentLyrics;
  bool _currentLyricsSaved = false;
  String? _lyricsSaveNote;
  List<LyricsData> _lyricsSearchResults = [];
  bool _isLoadingLyrics = false;
  bool _isTranslatingLyrics = false;
  LyricsTranslationMode _translationMode = LyricsTranslationMode.off;
  String _translatedTrackTitle = '';
  String? _lyricsError;
  int _lyricsOffsetMs = 0;

  CassetteSkin _currentSkin = CassetteSkin.presets.first;
  bool _isSideB = false;
  bool _sfxEnabled = true;
  bool _analogVu = true;
  bool _isDarkMode = true;
  bool _lockScreenLyrics = true;
  bool _shuffle = false;
  bool _repeatOne = false;
  bool _isEjected = false;

  bool _isPlaying = false;
  bool _isBuffering = false;
  TapeTransportMode _transportMode = TapeTransportMode.stopped;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  double _volume = 85.0;
  String? _statusMessage;

  AudioController({
    StorageService? storage,
    SfxService? sfx,
    LibraryScanner? scanner,
    PermissionService? permissions,
    LyricsService? lyricsService,
    TranslationService? translationService,
    NativeMediaBridge? mediaBridge,
    bool enableAudioEngine = true,
    String? initialStatusMessage,
  })  : _storage = storage ?? StorageService(),
        _scanner = scanner ?? LibraryScanner(),
        _permissions = permissions ?? PermissionService(),
        _lyricsService = lyricsService ?? LyricsService(),
        _translationService = translationService ?? TranslationService(),
        _mediaBridge =
            mediaBridge ?? NativeMediaBridge(enableNative: enableAudioEngine),
        _enableAudioEngine = enableAudioEngine,
        _statusMessage = initialStatusMessage,
        _sfx = sfx ?? SfxService(enableAudioEngine: enableAudioEngine) {
    _bindMediaBridge();
    if (_enableAudioEngine) {
      _initPlayer();
    }
    _hydrate();
  }

  void _bindMediaBridge() {
    _mediaBridge.onPlay = playOrResume;
    _mediaBridge.onPause = () => pauseOnly(playSfx: false);
    _mediaBridge.onTogglePlayPause = togglePlayPause;
    _mediaBridge.onStop = () => stop(playSfx: false);
    _mediaBridge.onNext = nextTrack;
    _mediaBridge.onPrev = previousTrack;
    _mediaBridge.onSeek = seek;
    _mediaBridge.onToggleShuffle = toggleShuffle;
    _mediaBridge.onDuck = () => _setDucked(true);
    _mediaBridge.onUnduck = () => _setDucked(false);
    _mediaBridge.onAudioLevel = (left, right) {
      if (!_disposed && _realAudioVu && _isPlaying && _isAppInForeground) {
        liveAudioLevels.value = (left, right);
      }
    };
    _mediaBridge.onPlayMediaId = (mediaId) async {
      if (mediaId == '__retrotape_shuffle_all__') {
        await playShuffledLibrary(playSfx: false);
        return;
      }
      if (mediaId == '__retrotape_shuffle_favorites__') {
        await playShuffledFavorites(playSfx: false);
        return;
      }
      final all = [..._localTracks, ..._radioStations];
      for (final item in all) {
        if (item.id == mediaId) {
          await playItem(item, playSfx: false);
          return;
        }
      }
    };
  }

  Future<void> _syncVisualizerState() async {
    final shouldRun = _realAudioVu &&
        _isPlaying &&
        _isAppInForeground &&
        _mediaBridge.isAndroidSupported;
    if (shouldRun && !_visualizerRunning) {
      final started = await _mediaBridge.startAudioVisualizer();
      _visualizerRunning = started;
      if (!started) {
        liveAudioLevels.value = (0.0, 0.0);
      }
    } else if (!shouldRun && _visualizerRunning) {
      _visualizerRunning = false;
      liveAudioLevels.value = (0.0, 0.0);
      await _mediaBridge.stopAudioVisualizer();
    }
  }

  Future<void> _setDucked(bool ducked) async {
    if (_isDucked == ducked) return;
    _isDucked = ducked;
    await _applyEffectiveVolume();
  }

  /// Detects libmpv audio filter graph initialization errors so we can self-heal
  /// playback automatically instead of leaving the user in silence.
  static bool isAudioFilterError(String err) {
    final lower = err.toLowerCase();
    return lower.contains('audio filter initialized failed') ||
        lower.contains('audio filter') ||
        lower.contains("creating filter 'lavfi'") ||
        lower.contains('parsing the filter graph failed') ||
        lower.contains('no such filter') ||
        lower.contains('aresample');
  }

  Future<void> _applyEffectiveVolume() async {
    final player = _player;
    if (player == null) return;
    final duckMult = _isDucked ? 0.25 : 1.0;
    final preampMult = _equalizer.preampGainMultiplier;
    final targetVol = (_volume *
            duckMult *
            preampMult *
            _sleepFadeMultiplier *
            _crossfadeMultiplier)
        .clamp(0.0, 200.0);
    if (targetVol > 100.0) {
      final platform = player.platform;
      if (platform is NativePlayer) {
        try {
          await platform.setProperty('volume-max', '200');
          await platform.setProperty('volume', targetVol.toStringAsFixed(1));
          return;
        } catch (_) {}
      }
      await player.setVolume(100.0);
      return;
    }
    await player.setVolume(targetVol);
  }

  Future<void> _applyGaplessToPlayer() async {
    final player = _player;
    if (player == null) return;
    final platform = player.platform;
    if (platform is NativePlayer) {
      try {
        await platform.setProperty(
          'gapless-audio',
          _gaplessEnabled ? 'yes' : 'no',
        );
        await platform.setProperty(
          'prefetch-playlist',
          _gaplessEnabled ? 'yes' : 'no',
        );
      } catch (_) {}
    }
  }

  Future<void> _applyEqualizerToPlayer({bool forceClear = false}) async {
    final player = _player;
    if (player == null) return;
    final platform = player.platform;
    if (platform is NativePlayer) {
      try {
        // Native libmpv ReplayGain loudness normalization (0% filter crash risk)
        await platform.setProperty(
          'replaygain',
          _equalizer.normalizeLoudness ? 'track' : 'no',
        );
        await platform.setProperty('replaygain-clip', 'no');
      } catch (_) {}

      final desiredAf =
          (forceClear || _afBypassedForSession) ? '' : _equalizer.buildMpvAudioFilter();
      if (forceClear || desiredAf != _lastAppliedAf) {
        try {
          await platform.setProperty('af', desiredAf);
          _lastAppliedAf = desiredAf;
        } catch (_) {
          // If setting a filter throws synchronously, clear af cleanly
          try {
            await platform.setProperty('af', '');
            _lastAppliedAf = '';
          } catch (_) {}
        }
      }
    }
    await _applyEffectiveVolume();
  }

  Future<void> _recoverFromAudioFilterError() async {
    final item = _currentItem;
    final player = _player;
    if (item == null || player == null) return;
    if (_afRecoveryTrackUri == item.uri && _afRecoveryAttempts >= 1) {
      return;
    }
    _afRecoveryTrackUri = item.uri;
    _afRecoveryAttempts++;
    _afBypassedForSession = true;

    // Clear libmpv audio filter immediately and disable failing EQ/Dolby toggles
    // so subsequent tracks also open cleanly without repeating the error.
    if (_equalizer.enabled || _equalizer.warmTapeMode) {
      _equalizer = _equalizer.copyWith(enabled: false, warmTapeMode: false);
      unawaited(_storage.saveEqualizer(_equalizer));
    }
    await _applyEqualizerToPlayer(forceClear: true);

    final resumePos = (!item.isStream && _position > Duration.zero)
        ? _position
        : _pendingSeekAfterOpen;
    _statusMessage =
        'Filtro DSP desactivado automáticamente por compatibilidad. Reproduciendo audio directo...';
    notifyListeners();

    try {
      if (resumePos != null && resumePos > Duration.zero) {
        _pendingSeekAfterOpen = resumePos;
      }
      await player.open(Media(item.uri), play: true);
      await _applyEffectiveVolume();
    } catch (_) {}
  }

  String _currentActiveLyricLine() {
    if (!_lockScreenLyrics) return '';
    final lyrics = _currentLyrics;
    if (lyrics == null || !lyrics.hasSynced) return '';
    final idx = lyrics.activeIndexAt(
      _position,
      offset: Duration(milliseconds: _lyricsOffsetMs),
    );
    if (idx < 0 || idx >= lyrics.syncedLines.length) return '';
    final orig = lyrics.syncedLines[idx].text.trim();
    if (_translationMode == LyricsTranslationMode.off ||
        !lyrics.hasTranslation) {
      return orig;
    }
    final es = lyrics.translatedLineAt(idx);
    if (es == null || es.toLowerCase() == orig.toLowerCase()) {
      return orig;
    }
    if (_translationMode == LyricsTranslationMode.spanishOnly) {
      return es;
    }
    return '$orig · $es';
  }

  /// Returns the Spanish translation for the currently active synced verse, if available.
  String? currentActiveTranslatedLyricLine() {
    if (_translationMode == LyricsTranslationMode.off) return null;
    final lyrics = _currentLyrics;
    if (lyrics == null || !lyrics.hasSynced || !lyrics.hasTranslation) {
      return null;
    }
    final idx = lyrics.activeIndexAt(
      _position,
      offset: Duration(milliseconds: _lyricsOffsetMs),
    );
    return lyrics.translatedLineAt(idx);
  }

  Future<void> _syncNativeMedia({bool forceActive = false}) async {
    final item = _currentItem;
    if (item == null) return;
    final activeLine = _currentActiveLyricLine();
    _lastSentLyricLine = activeLine;
    final err = await _mediaBridge.updatePlayback(
      item: item,
      isPlaying: forceActive ? true : _isPlaying,
      isBuffering: _isBuffering,
      position: _position,
      duration: _duration,
      accentColorArgb: _currentSkin.labelAccent.toARGB32(),
      shellColorArgb: _currentSkin.shellPrimary.toARGB32(),
      labelBgColorArgb: _currentSkin.labelBackground.toARGB32(),
      labelTextColorArgb: _currentSkin.labelText.toARGB32(),
      skinName: _currentSkin.name,
      shuffleEnabled: _shuffle,
      lyricLine: activeLine.isNotEmpty
          ? activeLine
          : (item.isStream && _liveIcyTitle.isNotEmpty ? _liveIcyTitle : ''),
    );
    if (err != null && _statusMessage == null) {
      _statusMessage = err;
      notifyListeners();
    }
  }

  void _syncNativeCatalog() {
    _mediaBridge.syncCatalog(
      localTracks: _localTracks,
      radioStations: _radioStations,
      favoriteIds: _favoriteIds,
      mixtapes: _mixtapes,
    );
  }

  void setAppInForeground(bool foreground) {
    if (_isAppInForeground == foreground) return;
    _isAppInForeground = foreground;
    _syncVisualizerState();
    if (!foreground) {
      _persistCurrentPositionNow();
    } else {
      _lastUiPositionNotify = DateTime.now();
      unawaited(refreshBatteryOptimizationStatus());
      notifyListeners();
    }
  }

  Future<void> refreshBatteryOptimizationStatus() async {
    if (!_mediaBridge.isAndroidSupported) return;
    final ignoring = await _mediaBridge.isIgnoringBatteryOptimizations();
    if (!_disposed && ignoring != _ignoringBatteryOptimizations) {
      _ignoringBatteryOptimizations = ignoring;
      notifyListeners();
    }
  }

  Future<void> requestDisableBatteryOptimization() async {
    await _sfx.play(MechanicalSound.buttonClick);
    if (!_mediaBridge.isAndroidSupported) return;
    await _mediaBridge.requestIgnoreBatteryOptimizations();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    await refreshBatteryOptimizationStatus();
  }

  void _persistCurrentPositionNow() {
    final item = _currentItem;
    if (item == null || item.isStream) return;
    _storage.saveLastPositionMs(_position.inMilliseconds);
  }

  // Getters
  List<AudioItem> get localTracks => List.unmodifiable(_localTracks);
  List<String> get libraryFolders => List.unmodifiable(_libraryFolders);
  List<AudioItem> get radioStations => List.unmodifiable(_radioStations);
  AudioItem? get currentItem => _currentItem;
  bool get isScanningLibrary => _isScanningLibrary;
  int get scanFoundCount => _scanFoundCount;
  bool get needsAndroidFolderPermission => _needsAndroidFolderPermission;

  LyricsData? get currentLyrics => _currentLyrics;
  bool get currentLyricsSaved => _currentLyricsSaved;
  String? get lyricsSaveNote => _lyricsSaveNote;
  List<LyricsData> get lyricsSearchResults =>
      List.unmodifiable(_lyricsSearchResults);
  bool get isLoadingLyrics => _isLoadingLyrics;
  bool get isTranslatingLyrics => _isTranslatingLyrics;
  LyricsTranslationMode get translationMode => _translationMode;
  String get translatedTrackTitle => _translatedTrackTitle;
  String? get lyricsError => _lyricsError;
  int get lyricsOffsetMs => _lyricsOffsetMs;

  CassetteSkin get currentSkin => _currentSkin;
  bool get isSideB => _isSideB;
  bool get sfxEnabled => _sfxEnabled;
  bool get analogVu => _analogVu;
  bool get isDarkMode => _isDarkMode;
  bool get lockScreenLyrics => _lockScreenLyrics;
  bool get supportsHomeScreenWidget => _mediaBridge.isAndroidSupported;
  bool get ignoringBatteryOptimizations => _ignoringBatteryOptimizations;
  EqualizerSettings get equalizer => _equalizer;
  bool get gaplessEnabled => _gaplessEnabled;
  int get crossfadeSeconds => _crossfadeSeconds;
  bool get isContinuousScrubbing => _isContinuousScrubbing;
  bool get isBatchFetchingLyrics => _isBatchFetchingLyrics;
  int get batchLyricsProcessed => _batchLyricsProcessed;
  int get batchLyricsTotal => _batchLyricsTotal;
  int get batchLyricsSaved => _batchLyricsSaved;
  bool get ignoreShortAudio => _ignoreShortAudio;
  bool get realAudioVu => _realAudioVu;
  bool get isRealAudioVuActive => _realAudioVu && _visualizerRunning;
  Set<String> get favoriteIds => Set.unmodifiable(_favoriteIds);
  List<Mixtape> get mixtapes => List.unmodifiable(_mixtapes);
  String? get activeMixtapeId => _activeMixtapeId;
  bool get playingFavoritesOnly => _playingFavoritesOnly;
  String? get activeFolderLabel => _activeFolderLabel;
  int get activeFolderTrackCount => _activeFolderTracks.length;
  List<AudioItem> get upNextQueue => List.unmodifiable(_upNextQueue);
  String get liveIcyTitle => _liveIcyTitle;

  Mixtape? get activeMixtape {
    final id = _activeMixtapeId;
    if (id == null) return null;
    for (final m in _mixtapes) {
      if (m.id == id) return m;
    }
    return null;
  }

  bool isFavorite(String id) => _favoriteIds.contains(id);

  List<AudioItem> get favoriteTracks {
    final byId = <String, AudioItem>{
      for (final t in _localTracks) t.id: t,
      for (final r in _radioStations) r.id: r,
    };
    return _favoriteIds.map((id) => byId[id]).whereType<AudioItem>().toList();
  }

  List<AudioItem> resolveMixtapeSideTracks(Mixtape mixtape,
      {required bool isSideB}) {
    final byId = <String, AudioItem>{
      for (final t in _localTracks) t.id: t,
      for (final r in _radioStations) r.id: r,
    };
    return mixtape
        .trackIdsForSide(isSideB)
        .map((id) => byId[id])
        .whereType<AudioItem>()
        .toList();
  }

  /// Displays live ICY radio track title when streaming, otherwise track subtitle.
  String get effectiveDisplaySubtitle {
    final item = _currentItem;
    if (item == null) return 'Elige una carpeta o emisora';
    if (item.isStream && _liveIcyTitle.isNotEmpty) {
      return '♪ $_liveIcyTitle';
    }
    return item.subtitle;
  }

  /// Uses live ICY radio song title when streaming so 1-tap lyrics search finds the live radio song!
  String get effectiveLyricsSearchQuery {
    final item = _currentItem;
    if (item == null) return '';
    if (item.isStream && _liveIcyTitle.isNotEmpty) {
      return _liveIcyTitle;
    }
    return item.lyricsSearchQuery;
  }

  Duration? get sleepTimerRemaining => _sleepTimerRemaining;
  int? get selectedSleepMinutes => _selectedSleepMinutes;
  bool get stopAfterCurrentTrack => _stopAfterCurrentTrack;
  bool get isSleepTimerActive =>
      _sleepTimerRemaining != null || _stopAfterCurrentTrack;
  bool get shuffle => _shuffle;
  bool get repeatOne => _repeatOne;
  bool get isEjected => _isEjected;
  bool get isPlaying => _isPlaying;
  bool get isBuffering => _isBuffering;
  TapeTransportMode get transportMode => _transportMode;
  Duration get position => _position;
  Duration get duration => _duration;
  double get volume => _volume;
  String? get statusMessage => _statusMessage;

  List<String> get discoveredAlbums {
    final albums = _localTracks
        .map((t) => t.displayAlbum)
        .where((f) => f.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return albums;
  }

  double get progress {
    if (_currentItem == null) return 0.15;
    if (_currentItem!.isStream || _duration.inMilliseconds <= 0) {
      return 0.45;
    }
    return (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
  }

  void _initPlayer() {
    try {
      // Ultra-low-power audio-only configuration: 4 MB buffer (instead of 32 MB
      // video default) & disabled video/cover-art decode threads in libmpv!
      final player = Player(
        configuration: const PlayerConfiguration(
          bufferSize: 4 * 1024 * 1024,
          title: 'RetroTape',
          osc: false,
        ),
      );
      _player = player;

      final nativeInit = player.platform;
      if (nativeInit is NativePlayer) {
        unawaited(() async {
          try {
            await nativeInit.setProperty('vid', 'no');
            await nativeInit.setProperty('audio-display', 'no');
            await nativeInit.setProperty('vo', 'null');
            await nativeInit.setProperty('demuxer-max-bytes', '4MiB');
            await nativeInit.setProperty('demuxer-max-back-bytes', '1MiB');
            await nativeInit.setProperty('ad-lavc-threads', '1');
            await nativeInit.setProperty('volume-max', '200');
          } catch (_) {}
        }());
      }
      unawaited(refreshBatteryOptimizationStatus());

      _subs.add(player.stream.playing.listen((playing) {
        _isPlaying = playing;
        if (playing) {
          if (_transportMode != TapeTransportMode.fastForward &&
              _transportMode != TapeTransportMode.rewind) {
            _transportMode = TapeTransportMode.playing;
          }
          _isEjected = false;
        } else if (_transportMode == TapeTransportMode.playing) {
          _transportMode = TapeTransportMode.paused;
        }
        _syncVisualizerState();
        _syncNativeMedia();
        notifyListeners();
      }));

      // Observe live ICY / media-title metadata for online radio stations via libmpv
      final platform = player.platform;
      if (platform is NativePlayer) {
        void handleLiveMeta(String raw) {
          final item = _currentItem;
          if (item == null || !item.isStream) return;
          final cleaned = raw.trim();
          if (cleaned.isEmpty ||
              cleaned.startsWith('http://') ||
              cleaned.startsWith('https://') ||
              cleaned.toLowerCase() == item.title.toLowerCase()) {
            return;
          }
          if (cleaned != _liveIcyTitle) {
            _liveIcyTitle = cleaned;
            _syncNativeMedia();
            notifyListeners();
          }
        }

        platform.observeProperty('metadata/by-key/icy-title', (val) async {
          handleLiveMeta(val);
        });
        platform.observeProperty('media-title', (val) async {
          handleLiveMeta(val);
        });
      }

      _subs.add(player.stream.buffering.listen((buffering) {
        _isBuffering = buffering;
        _syncNativeMedia();
        notifyListeners();
      }));

      _subs.add(player.stream.position.listen((pos) {
        if (_isContinuousScrubbing) return;
        _position = pos;
        final now = DateTime.now();

        // Check whether we are inside the active crossfade tail window
        final isInCrossfadeTail = _isPlaying &&
            _crossfadeSeconds > 0 &&
            !(_currentItem?.isStream ?? true) &&
            !_repeatOne &&
            !_stopAfterCurrentTrack &&
            _duration.inSeconds > _crossfadeSeconds + 4 &&
            (_duration - pos).inMilliseconds <= (_crossfadeSeconds + 2) * 1000;

        // MASSIVE BATTERY SAVINGS: when app is backgrounded / screen is off,
        // ignore high-frequency (~30-60 Hz) libmpv position callbacks and sample
        // at most once per second (1 Hz) unless actively crossfading!
        if (!_isAppInForeground &&
            !isInCrossfadeTail &&
            now.difference(_lastBgPositionCheck).inMilliseconds < 1000) {
          return;
        }
        _lastBgPositionCheck = now;

        // Smooth Crossfade fade-out approaching end of local track
        if (isInCrossfadeTail) {
          final remMs = (_duration - pos).inMilliseconds;
          final fadeWindowMs = _crossfadeSeconds * 1000;
          if (remMs > 0 && remMs <= fadeWindowMs) {
            final ratio = (remMs / fadeWindowMs).clamp(0.08, 1.0);
            if ((ratio - _crossfadeMultiplier).abs() >= 0.04) {
              _crossfadeMultiplier = ratio;
              _applyEffectiveVolume();
            }
            if (remMs <= 550 && !_crossfadeAdvanceTriggered) {
              _crossfadeAdvanceTriggered = true;
              nextTrack(autoAdvance: true, fadeIn: true);
              return;
            }
          } else if (_crossfadeMultiplier < 0.99 && _fadeInTimer == null) {
            _crossfadeMultiplier = 1.0;
            _applyEffectiveVolume();
          }
        }

        final activeLine = _currentActiveLyricLine();
        final lyricChanged = activeLine != _lastSentLyricLine;

        // Push native IPC ONLY when a live lyric actually changed (throttled to
        // >= 3s in background; Android native service also skips all bitmap/widget
        // work when screen is off!). MediaSession natively extrapolates seekbar
        // progress without needing periodic position pings.
        if (_isPlaying &&
            lyricChanged &&
            (_isAppInForeground ||
                now.difference(_lastMediaSync).inMilliseconds >= 3000)) {
          _lastSentLyricLine = activeLine;
          _lastMediaSync = now;
          _syncNativeMedia();
        }

        // Persist playback position every 30s while playing (plus immediately on
        // pause, stop, track change, and app background) to cut background flash I/O 83%.
        if (_isPlaying &&
            !(_currentItem?.isStream ?? true) &&
            now.difference(_lastPositionSaved).inSeconds >= 30) {
          _lastPositionSaved = now;
          _storage.saveLastPositionMs(pos.inMilliseconds);
        }

        // Skip redundant UI tree rebuilds when backgrounded / screen-off, and
        // throttle foreground position rebuilds to ~4 Hz (250 ms) unless lyrics changed.
        if (_isAppInForeground &&
            (lyricChanged ||
                now.difference(_lastUiPositionNotify).inMilliseconds >= 250)) {
          _lastUiPositionNotify = now;
          notifyListeners();
        }
      }));

      _subs.add(player.stream.duration.listen((dur) {
        _duration = dur;
        final pendingSeek = _pendingSeekAfterOpen;
        if (pendingSeek != null && dur > Duration.zero) {
          _pendingSeekAfterOpen = null;
          final clamped = Duration(
            milliseconds: pendingSeek.inMilliseconds.clamp(
              0,
              max(0, dur.inMilliseconds - 1000),
            ),
          );
          if (clamped > Duration.zero) {
            _position = clamped;
            _player?.seek(clamped);
          }
        }
        _syncNativeMedia();
        notifyListeners();
      }));

      _subs.add(player.stream.completed.listen((completed) {
        if (completed && _currentItem != null && !_currentItem!.isStream) {
          if (_stopAfterCurrentTrack) {
            _stopAfterCurrentTrack = false;
            stop(playSfx: true);
            _statusMessage = 'Temporizador: reproducción detenida al terminar la pista.';
            notifyListeners();
            return;
          }
          if (_repeatOne) {
            playItem(_currentItem!, playSfx: false);
          } else {
            nextTrack(autoAdvance: true);
          }
        }
      }));

      _subs.add(player.stream.error.listen((err) {
        if (err.isEmpty) return;
        if (isAudioFilterError(err) && _currentItem != null) {
          unawaited(_recoverFromAudioFilterError());
          return;
        }
        _statusMessage = 'Error de reproducción: $err';
        notifyListeners();
      }));
    } catch (e) {
      _statusMessage = 'Motor de audio no disponible: $e';
    }
  }

  Future<void> _hydrate() async {
    try {
      _localTracks = await _storage.loadLocalTracks();
      _libraryFolders = await _storage.loadLibraryFolders();
      _radioStations = await _storage.loadRadioStations();
      final skinId = await _storage.loadSkinId();
      _currentSkin = CassetteSkin.byId(skinId);
      _sfxEnabled = await _storage.loadSfxEnabled();
      _sfx.enabled = _sfxEnabled;
      _analogVu = await _storage.loadAnalogVu();
      _isDarkMode = await _storage.loadDarkMode();
      _lockScreenLyrics = await _storage.loadLockScreenLyrics();
      _translationMode = await _storage.loadLyricsTranslationMode();
      _equalizer = await _storage.loadEqualizer();
      _gaplessEnabled = await _storage.loadGapless();
      _crossfadeSeconds = await _storage.loadCrossfadeSeconds();
      _ignoreShortAudio = await _storage.loadIgnoreShortAudio();
      _realAudioVu = await _storage.loadRealAudioVu();
      _favoriteIds = await _storage.loadFavorites();
      _mixtapes = await _storage.loadMixtapes();
      _shuffle = await _storage.loadShuffle();
      _repeatOne = await _storage.loadRepeatOne();
      _volume = await _storage.loadVolume();
      await _applyEffectiveVolume();
      await _applyEqualizerToPlayer();
      await _applyGaplessToPlayer();

      // Restore the exact last played track (and timestamp for local files)
      if (_currentItem == null) {
        final lastId = await _storage.loadLastTrackId();
        final lastUri = await _storage.loadLastTrackUri();
        final all = [..._localTracks, ..._radioStations];
        AudioItem? restored;
        if (lastId != null && lastId.isNotEmpty) {
          for (final t in all) {
            if (t.id == lastId) {
              restored = t;
              break;
            }
          }
        }
        if (restored == null && lastUri != null && lastUri.isNotEmpty) {
          for (final t in all) {
            if (t.uri == lastUri) {
              restored = t;
              break;
            }
          }
        }
        if (restored != null) {
          _currentItem = restored;
          if (!restored.isStream) {
            final lastPosMs = await _storage.loadLastPositionMs();
            if (lastPosMs > 1500) {
              _position = Duration(milliseconds: lastPosMs);
              _pendingResumePosition = _position;
            }
          }
        } else if (_localTracks.isNotEmpty) {
          _currentItem = _localTracks.first;
        } else if (_radioStations.isNotEmpty) {
          _currentItem = _radioStations.first;
        }
      }
      if (_currentItem != null) {
        _loadOfflineLyricsFor(_currentItem!);
      }
      _syncNativeCatalog();
      notifyListeners();
    } catch (_) {}
  }

  /// Lets the user choose a folder and scans it recursively for audio files.
  Future<void> addLibraryFolder() async {
    await _sfx.play(MechanicalSound.buttonClick);
    try {
      await _permissions.requestAudioPermission();
      final selectedDir = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Elige la carpeta de tu biblioteca musical',
      );
      if (selectedDir == null || selectedDir.trim().isEmpty) return;

      final normalized = selectedDir.trim();
      if (!_libraryFolders.contains(normalized)) {
        _libraryFolders = [..._libraryFolders, normalized];
        await _storage.saveLibraryFolders(_libraryFolders);
      }
      await rescanLibrary();
    } catch (e) {
      _statusMessage = 'No se pudo seleccionar la carpeta: $e';
      notifyListeners();
    }
  }

  Future<void> removeLibraryFolder(String folderPath) async {
    await _sfx.play(MechanicalSound.buttonClick);
    _libraryFolders = _libraryFolders.where((f) => f != folderPath).toList();
    await _storage.saveLibraryFolders(_libraryFolders);
    await rescanLibrary();
  }

  Future<void> requestAndroidAllFilesAccess() async {
    await _sfx.play(MechanicalSound.buttonClick);
    await _permissions.requestAllFilesAccess();
    _statusMessage =
        'Cuando actives el permiso en Ajustes, regresa y toca "Re-escanear".';
    notifyListeners();
  }

  Future<void> rescanLibrary() async {
    if (_libraryFolders.isEmpty) {
      _statusMessage = 'Primero elige al menos una carpeta de música.';
      notifyListeners();
      return;
    }

    _isScanningLibrary = true;
    _scanFoundCount = 0;
    _needsAndroidFolderPermission = false;
    notifyListeners();

    try {
      await _permissions.requestAudioPermission();
      final result = await _scanner.scanFoldersRecursively(
        _libraryFolders,
        defaultSkinId: _currentSkin.id,
        ignoreShortAudio: _ignoreShortAudio,
        onProgress: (count) {
          _scanFoundCount = count;
          notifyListeners();
        },
      );

      final scannedUris = result.tracks.map((t) => t.uri).toSet();
      final manualExtras = _localTracks.where((existing) {
        if (scannedUris.contains(existing.uri)) return false;
        return !_libraryFolders.any((folder) => existing.uri.startsWith(folder));
      }).toList();

      _localTracks = [...result.tracks, ...manualExtras];
      await _storage.saveLocalTracks(_localTracks);
      _syncNativeCatalog();

      final hasAllFiles = await _permissions.hasAllFilesAccess();
      _needsAndroidFolderPermission = _permissions.isAndroid &&
          !hasAllFiles &&
          (result.hadPermissionError || result.tracks.isEmpty);

      if (result.tracks.isEmpty && _needsAndroidFolderPermission) {
        _statusMessage =
            'Android bloqueó la lectura recursiva. Toca "Permitir acceso" para escanear subcarpetas.';
      } else {
        final skippedNote = result.skippedShortCount > 0
            ? ' (${result.skippedShortCount} clips cortos <15s ignorados)'
            : '';
        _statusMessage =
            'Biblioteca actualizada: ${result.tracks.length} pista(s)$skippedNote en ${_libraryFolders.length} carpeta(s).';
      }

      if (_currentItem == null && _localTracks.isNotEmpty) {
        _currentItem = _localTracks.first;
        _loadOfflineLyricsFor(_currentItem!);
      }
    } catch (e) {
      _statusMessage = 'Error al escanear la biblioteca: $e';
    } finally {
      _isScanningLibrary = false;
      notifyListeners();
    }
  }

  Future<void> pickLocalAudioFiles() async {
    await _sfx.play(MechanicalSound.buttonClick);
    try {
      await _permissions.requestAudioPermission();
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: true,
      );
      if (result == null || result.files.isEmpty) return;

      final existingUris = _localTracks.map((t) => t.uri).toSet();
      final added = <AudioItem>[];
      for (final file in result.files) {
        final path = file.path;
        if (path == null || path.isEmpty || existingUris.contains(path)) {
          continue;
        }
        added.add(
          await LibraryScanner.readAudioItemWithMetadata(
            path,
            preferredSkinId: _currentSkin.id,
          ),
        );
      }

      if (added.isNotEmpty) {
        _localTracks = [..._localTracks, ...added];
        await _storage.saveLocalTracks(_localTracks);
        _syncNativeCatalog();
        _statusMessage = '${added.length} pista(s) añadidas a la biblioteca';
        if (_currentItem == null || _currentItem!.isStream) {
          await playItem(added.first, playSfx: true);
        } else {
          notifyListeners();
        }
      }
    } catch (e) {
      _statusMessage = 'No se pudieron abrir los archivos: $e';
      notifyListeners();
    }
  }

  Future<void> removeLocalTrack(String id) async {
    await _sfx.play(MechanicalSound.buttonClick);
    final wasCurrent = _currentItem?.id == id;
    _localTracks = _localTracks.where((t) => t.id != id).toList();
    await _storage.saveLocalTracks(_localTracks);
    _syncNativeCatalog();
    if (wasCurrent) {
      await stop(playSfx: false);
      _currentItem = _localTracks.isNotEmpty
          ? _localTracks.first
          : (_radioStations.isNotEmpty ? _radioStations.first : null);
    }
    notifyListeners();
  }

  Future<void> addRadioStation({
    required String name,
    required String url,
    required String genre,
    required String skinId,
  }) async {
    await _sfx.play(MechanicalSound.buttonClick);
    final trimmedUrl = url.trim();
    final normalizedGenre =
        AudioItem.radioGenres.contains(genre) ? genre : 'Rock';
    final station = AudioItem(
      id: 'radio_${DateTime.now().microsecondsSinceEpoch}',
      title: name.trim(),
      subtitle: genre.trim().isEmpty ? 'Emisora online' : genre.trim(),
      uri: trimmedUrl,
      isStream: true,
      preferredSkinId: skinId,
      genre: normalizedGenre,
    );
    _radioStations = [station, ..._radioStations];
    await _storage.saveRadioStations(_radioStations);
    _syncNativeCatalog();
    _statusMessage = 'Emisora "${station.title}" guardada';
    await playItem(station, playSfx: true);
  }

  Future<void> removeRadioStation(String id) async {
    await _sfx.play(MechanicalSound.buttonClick);
    final wasCurrent = _currentItem?.id == id;
    _radioStations = _radioStations.where((s) => s.id != id).toList();
    await _storage.markStationDeleted(id);
    await _storage.saveRadioStations(_radioStations);
    _syncNativeCatalog();
    if (wasCurrent) {
      await stop(playSfx: false);
      _currentItem = _radioStations.isNotEmpty ? _radioStations.first : null;
    }
    notifyListeners();
  }

  // ---- Lyrics Engine ----

  Future<void> _loadOfflineLyricsFor(AudioItem item) async {
    _currentLyrics = null;
    _currentLyricsSaved = false;
    _lyricsSaveNote = null;
    _translatedTrackTitle = '';
    _lyricsSearchResults = [];
    _lyricsError = null;
    _lyricsOffsetMs = 0;
    notifyListeners();

    final cached = await _lyricsService.loadCachedLyricsForItem(item);
    if (_currentItem?.id != item.id) return;

    LyricsData? loaded;
    String? note;

    final sidecar = await _lyricsService.loadLocalSidecarLrc(item);
    if (_currentItem?.id != item.id) return;
    if (sidecar != null) {
      loaded = sidecar;
      note = 'Cargada desde ${sidecar.source}';
      // Preserve previously cached Spanish translation on top of local .lrc sidecar
      if (cached != null && cached.hasTranslation) {
        final sameCount =
            cached.translatedSyncedLines.length == sidecar.syncedLines.length;
        loaded = sidecar.copyWith(
          translatedTitle: cached.translatedTitle,
          translatedPlainLyrics: cached.translatedPlainLyrics,
          translatedSyncedLines:
              sameCount ? cached.translatedSyncedLines : const [],
        );
      }
    } else if (cached != null) {
      loaded = cached;
      note = 'Guardada en memoria de RetroTape';
    } else {
      final embedded = await _lyricsService.loadEmbeddedLyrics(item);
      if (_currentItem?.id != item.id) return;
      if (embedded != null) {
        loaded = embedded;
        note = 'Cargada desde ${embedded.source}';
      }
    }

    if (loaded != null) {
      _currentLyrics = loaded;
      _currentLyricsSaved = true;
      _lyricsSaveNote = loaded.hasTranslation
          ? '$note · Traducción ES en caché'
          : note;
      if (loaded.translatedTitle.isNotEmpty) {
        _translatedTrackTitle = loaded.translatedTitle;
      }
      if (_isPlaying || _transportMode == TapeTransportMode.paused) {
        _syncNativeMedia();
      }
      notifyListeners();

      // If user left Spanish translation mode ON and this track isn't translated yet,
      // translate silently in background and cache offline!
      if (_translationMode != LyricsTranslationMode.off &&
          !loaded.hasTranslation &&
          _enableAudioEngine) {
        unawaited(translateCurrentLyricsToSpanish(silent: true));
      }
    }
  }

  /// Translates the active song's lyrics (or auto-fetches from LRCLIB first if missing)
  /// into Spanish line-by-line and caches the translation offline.
  Future<void> translateCurrentLyricsToSpanish({bool silent = false}) async {
    final item = _currentItem;
    if (item == null || _isTranslatingLyrics) return;

    _isTranslatingLyrics = true;
    _lyricsError = null;
    if (!silent) {
      await _sfx.play(MechanicalSound.buttonClick);
    }
    notifyListeners();

    try {
      LyricsData? lyrics = _currentLyrics;

      // If no lyrics are loaded yet, try fetching synced lyrics from LRCLIB first!
      if ((lyrics == null || lyrics.isEmpty) && !silent) {
        final query = effectiveLyricsSearchQuery.trim();
        if (query.isNotEmpty) {
          try {
            final results = await _lyricsService.searchOnline(query);
            final best = LyricsService.pickBestMatchForItem(item, results);
            if (_currentItem?.id != item.id) return;
            if (best != null && !best.isEmpty) {
              lyrics = best;
              _currentLyrics = best;
            }
          } catch (_) {}
        }
      }

      if (lyrics == null || lyrics.isEmpty) {
        // No lyrics found anywhere — still translate the track title!
        final titleToTranslate =
            item.isStream && _liveIcyTitle.isNotEmpty ? _liveIcyTitle : item.title;
        final translated =
            await _translationService.translateTextToSpanish(titleToTranslate);
        if (_currentItem?.id != item.id) return;
        _translatedTrackTitle = translated;
        if (_translationMode == LyricsTranslationMode.off) {
          _translationMode = LyricsTranslationMode.bilingual;
          await _storage.saveLyricsTranslationMode(_translationMode);
        }
        if (!silent) {
          _statusMessage = 'Título traducido: "$translated" (sin letra en LRCLIB).';
        }
        notifyListeners();
        return;
      }

      final translatedLyrics =
          await _translationService.translateLyricsToSpanish(lyrics);
      if (_currentItem?.id != item.id) return;

      _currentLyrics = translatedLyrics;
      _translatedTrackTitle = translatedLyrics.translatedTitle;
      if (_translationMode == LyricsTranslationMode.off) {
        _translationMode = LyricsTranslationMode.bilingual;
        await _storage.saveLyricsTranslationMode(_translationMode);
      }

      // Persist translation in offline cache so future plays load in 0ms without internet!
      await _lyricsService.saveLyricsForItem(item, translatedLyrics);
      _currentLyricsSaved = true;
      _lyricsSaveNote = 'Traducción al español guardada (caché offline)';
      if (!silent) {
        _statusMessage = 'Letra traducida al español y guardada para uso offline.';
      }
      if (_isPlaying || _transportMode == TapeTransportMode.paused) {
        await _syncNativeMedia();
      }
    } catch (e) {
      if (!silent) {
        _lyricsError = 'Error al traducir al español: $e';
      }
    } finally {
      _isTranslatingLyrics = false;
      notifyListeners();
    }
  }

  Future<void> setTranslationMode(LyricsTranslationMode mode) async {
    await _sfx.play(MechanicalSound.buttonClick);
    _translationMode = mode;
    await _storage.saveLyricsTranslationMode(mode);
    if (mode != LyricsTranslationMode.off &&
        _currentItem != null &&
        (_currentLyrics == null || !_currentLyrics!.hasTranslation) &&
        !_isTranslatingLyrics) {
      unawaited(translateCurrentLyricsToSpanish(silent: false));
    }
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      await _syncNativeMedia();
    }
    notifyListeners();
  }

  Future<void> cycleTranslationMode() async {
    final next = switch (_translationMode) {
      LyricsTranslationMode.off => LyricsTranslationMode.bilingual,
      LyricsTranslationMode.bilingual => LyricsTranslationMode.spanishOnly,
      LyricsTranslationMode.spanishOnly => LyricsTranslationMode.off,
    };
    await setTranslationMode(next);
  }

  Future<void> searchSyncedLyrics(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _lyricsError = 'Escribe el nombre de una canción o artista.';
      notifyListeners();
      return;
    }

    _isLoadingLyrics = true;
    _lyricsError = null;
    _lyricsSearchResults = [];
    notifyListeners();

    try {
      final results = await _lyricsService.searchOnline(trimmed);
      _lyricsSearchResults = results;
      if (results.isEmpty) {
        _lyricsError =
            'No se encontraron letras para "$trimmed". Prueba simplificando el título o usa "Pegar / Editar".';
      }
    } catch (e) {
      _lyricsError = 'No se pudo conectar a LRCLIB: $e';
    } finally {
      _isLoadingLyrics = false;
      notifyListeners();
    }
  }

  /// Loads a found lyric result for preview; user can also explicitly save it
  /// (and we offer a prominent Guardar button to persist it as .lrc/.txt + cache).
  Future<void> selectLyricsResult(LyricsData lyrics) async {
    await _sfx.play(MechanicalSound.buttonClick);
    _currentLyrics = lyrics;
    _currentLyricsSaved = false;
    _lyricsSaveNote = 'Vista previa — toca "Guardar" para asignarla a esta canción';
    _lyricsSearchResults = [];
    _lyricsError = null;
    _lyricsOffsetMs = 0;
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      await _syncNativeMedia();
    }
    notifyListeners();
  }

  /// Explicitly saves the active lyrics to persistent cache and sidecar `.lrc`/`.txt`.
  Future<void> saveCurrentLyrics() async {
    final item = _currentItem;
    final lyrics = _currentLyrics;
    if (item == null || lyrics == null || lyrics.isEmpty) return;

    await _sfx.play(MechanicalSound.buttonClick);
    final result = await _lyricsService.saveLyricsForItem(item, lyrics);
    if (result.savedAnywhere) {
      _currentLyricsSaved = true;
      if (result.savedSidecarPath != null) {
        final ext = result.savedSidecarPath!.endsWith('.lrc') ? '.lrc' : '.txt';
        _lyricsSaveNote =
            'Guardada en RetroTape y como archivo $ext junto a la canción';
      } else {
        _lyricsSaveNote = 'Guardada en memoria local para "${item.title}"';
      }
      _statusMessage = _lyricsSaveNote;
    } else {
      _lyricsSaveNote = 'No se pudo guardar la letra';
    }
    notifyListeners();
  }

  /// Saves user-written or pasted lyrics (plain text or LRC timestamps) for the current song.
  Future<void> saveManualLyrics(String rawText) async {
    final item = _currentItem;
    final trimmed = rawText.trim();
    if (item == null || trimmed.isEmpty) return;

    final parsedSynced = LyricsData.parseLrc(trimmed);
    final manual = LyricsData(
      trackName: item.title,
      artistName: item.artist.isNotEmpty ? item.artist : item.subtitle,
      albumName: item.folder,
      rawSyncedLyrics: parsedSynced.isNotEmpty ? trimmed : '',
      plainLyrics: parsedSynced.isEmpty ? trimmed : '',
      syncedLines: parsedSynced,
      source: 'Manual',
    );
    _currentLyrics = manual;
    _lyricsSearchResults = [];
    _lyricsError = null;
    await saveCurrentLyrics();
  }

  void adjustLyricsOffset(int deltaMs) {
    _lyricsOffsetMs = (_lyricsOffsetMs + deltaMs).clamp(-15000, 15000);
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      _syncNativeMedia();
    }
    notifyListeners();
  }

  void resetLyricsOffset() {
    _lyricsOffsetMs = 0;
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      _syncNativeMedia();
    }
    notifyListeners();
  }

  Future<void> clearCurrentLyrics() async {
    await _sfx.play(MechanicalSound.buttonClick);
    if (_currentItem != null) {
      await _lyricsService.clearCachedLyricsForItem(_currentItem!);
    }
    _currentLyrics = null;
    _currentLyricsSaved = false;
    _lyricsSaveNote = null;
    _lyricsError = null;
    _lastSentLyricLine = '';
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      await _syncNativeMedia();
    }
    notifyListeners();
  }

  Future<void> toggleLockScreenLyrics() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _lockScreenLyrics = !_lockScreenLyrics;
    await _storage.saveLockScreenLyrics(_lockScreenLyrics);
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      await _syncNativeMedia();
    }
    notifyListeners();
  }

  Future<void> pinHomeScreenWidget() async {
    await _sfx.play(MechanicalSound.buttonClick);
    if (!_mediaBridge.isAndroidSupported) {
      _statusMessage =
          'El widget de pantalla de inicio cassette está disponible en Android.';
      notifyListeners();
      return;
    }
    final requested = await _mediaBridge.requestPinWidget();
    if (requested) {
      _statusMessage =
          'Confirma en el aviso del sistema para fijar el widget RetroTape Cassette en tu pantalla de inicio.';
    } else {
      _statusMessage =
          'Mantén pulsada tu pantalla de inicio → Widgets → RetroTape Cassette para añadirlo.';
    }
    notifyListeners();
  }

  // ---- Playback Transport ----

  Future<void> _ensureNotificationPermission() async {
    if (_requestedNotificationPerm || !_enableAudioEngine) return;
    _requestedNotificationPerm = true;
    await _permissions.requestNotificationPermission();
  }

  Future<void> playItem(
    AudioItem item, {
    bool playSfx = true,
    Duration? startAt,
    bool fadeIn = false,
  }) async {
    await _ensureNotificationPermission();
    await _mediaBridge.requestAudioFocus();
    _stopScrubTimerInternal();
    _fadeInTimer?.cancel();
    _fadeInTimer = null;
    _crossfadeAdvanceTriggered = false;
    _crossfadeMultiplier = (fadeIn && _crossfadeSeconds > 0) ? 0.15 : 1.0;
    _isDucked = false;
    _currentItem = item;
    if (_afRecoveryTrackUri != item.uri) {
      _afRecoveryTrackUri = item.uri;
      _afRecoveryAttempts = 0;
    }
    _isEjected = false;
    _statusMessage = null;
    _pendingResumePosition = Duration.zero;
    final initialPos =
        (!item.isStream && startAt != null && startAt > Duration.zero)
            ? startAt
            : Duration.zero;
    _position = initialPos;
    _duration = Duration.zero;
    _pendingSeekAfterOpen = initialPos > Duration.zero ? initialPos : null;
    _lastSentLyricLine = '';
    _liveIcyTitle = '';
    _transportMode = TapeTransportMode.playing;
    _storage.saveLastTrack(item.id, item.uri);
    _storage.saveLastPositionMs(initialPos.inMilliseconds);
    notifyListeners();
    await _syncNativeMedia(forceActive: true);

    _loadOfflineLyricsFor(item);

    if (playSfx) {
      await _sfx.play(MechanicalSound.playClunk);
    }

    if (_player != null) {
      try {
        await _player!.open(Media(item.uri), play: true);
        await _applyEffectiveVolume();
        await _applyEqualizerToPlayer();
        await _applyGaplessToPlayer();
        if (fadeIn && _crossfadeSeconds > 0) {
          _startCrossfadeIn();
        }
      } catch (e) {
        _statusMessage = 'Error al abrir audio: $e';
        _transportMode = TapeTransportMode.stopped;
        _isPlaying = false;
        _pendingSeekAfterOpen = null;
        await _mediaBridge.stopPlayback();
        notifyListeners();
      }
    } else {
      _isPlaying = true;
      await _syncNativeMedia(forceActive: true);
      notifyListeners();
    }
  }

  Future<void> playOrResume() async {
    await _ensureNotificationPermission();
    if (_currentItem == null) {
      if (_localTracks.isNotEmpty) {
        await playItem(_localTracks.first);
      } else if (_radioStations.isNotEmpty) {
        await playItem(_radioStations.first);
      } else {
        await _sfx.play(MechanicalSound.buttonClick);
        _statusMessage = 'Añade una carpeta de música o elige una emisora online';
        notifyListeners();
      }
      return;
    }

    await _sfx.play(MechanicalSound.playClunk);
    _isEjected = false;
    _statusMessage = null;

    if (_transportMode == TapeTransportMode.stopped) {
      final resumeAt = _pendingResumePosition;
      _pendingResumePosition = Duration.zero;
      await playItem(_currentItem!, playSfx: false, startAt: resumeAt);
    } else {
      await _mediaBridge.requestAudioFocus();
      _isDucked = false;
      await _applyEffectiveVolume();
      _transportMode = TapeTransportMode.playing;
      _isPlaying = true;
      await _syncNativeMedia(forceActive: true);
      notifyListeners();
      await _player?.play();
    }
  }

  /// Strictly pauses playback (used by AudioFocus loss / Android Auto / MediaSession).
  /// Never accidentally resumes if already paused.
  Future<void> pauseOnly({bool playSfx = false}) async {
    if (!_isPlaying && _transportMode != TapeTransportMode.playing) return;
    if (playSfx) {
      await _sfx.play(MechanicalSound.buttonClick);
    }
    _transportMode = TapeTransportMode.paused;
    _isPlaying = false;
    _persistCurrentPositionNow();
    await _syncNativeMedia();
    notifyListeners();
    await _player?.pause();
  }

  /// Deck PAUSE latch key: toggles between pause and resume when pressed by user.
  Future<void> pause() async {
    if (!_isPlaying && _transportMode == TapeTransportMode.paused) {
      await playOrResume();
      return;
    }
    await pauseOnly(playSfx: true);
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pauseOnly(playSfx: true);
    } else {
      await playOrResume();
    }
  }

  Future<void> stop({bool playSfx = true}) async {
    if (playSfx) {
      await _sfx.play(MechanicalSound.stopSnap);
    }
    _burstTimer?.cancel();
    _stopScrubTimerInternal();
    _fadeInTimer?.cancel();
    _fadeInTimer = null;
    _crossfadeMultiplier = 1.0;
    _crossfadeAdvanceTriggered = false;
    _transportMode = TapeTransportMode.stopped;
    _isPlaying = false;
    _isBuffering = false;
    _isDucked = false;
    _position = Duration.zero;
    _pendingResumePosition = Duration.zero;
    _pendingSeekAfterOpen = null;
    _lastSentLyricLine = '';
    _liveIcyTitle = '';
    _syncVisualizerState();
    _storage.saveLastPositionMs(0);
    await _mediaBridge.abandonAudioFocus();
    await _mediaBridge.stopPlayback();
    notifyListeners();
    await _player?.stop();
  }

  Future<void> seek(Duration target) async {
    if (_currentItem == null || _currentItem!.isStream) return;
    final clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(
        0,
        max(0, _duration.inMilliseconds),
      ),
    );
    _position = clamped;
    _storage.saveLastPositionMs(clamped.inMilliseconds);
    await _syncNativeMedia();
    notifyListeners();
    await _player?.seek(clamped);
  }

  Future<void> rewindBurst() async {
    await _sfx.play(MechanicalSound.tapeWhir);
    _triggerTransportBurst(TapeTransportMode.rewind);

    if (_currentItem == null) return;
    if (_currentItem!.isStream) {
      await previousTrack();
      return;
    }
    if (_position.inSeconds <= 3) {
      await previousTrack();
    } else {
      await seek(_position - const Duration(seconds: 10));
    }
  }

  Future<void> fastForwardBurst() async {
    await _sfx.play(MechanicalSound.tapeWhir);
    _triggerTransportBurst(TapeTransportMode.fastForward);

    if (_currentItem == null) return;
    if (_currentItem!.isStream) {
      await nextTrack();
      return;
    }
    if (_duration.inSeconds > 0 &&
        _position.inSeconds >= _duration.inSeconds - 4) {
      await nextTrack();
    } else {
      await seek(_position + const Duration(seconds: 10));
    }
  }

  void _triggerTransportBurst(TapeTransportMode burstMode) {
    _burstTimer?.cancel();
    _transportMode = burstMode;
    notifyListeners();
    _burstTimer = Timer(const Duration(milliseconds: 520), () {
      _transportMode = _isPlaying
          ? TapeTransportMode.playing
          : (_position > Duration.zero
              ? TapeTransportMode.paused
              : TapeTransportMode.stopped);
      notifyListeners();
    });
  }

  List<AudioItem> _activePlaybackList() {
    final mix = activeMixtape;
    if (mix != null) {
      final sideTracks = resolveMixtapeSideTracks(mix, isSideB: _isSideB);
      if (sideTracks.isNotEmpty) return sideTracks;
    }
    if (_playingFavoritesOnly) {
      final favs = favoriteTracks;
      if (favs.isNotEmpty) return favs;
    }
    if (_activeFolderTracks.isNotEmpty && !(_currentItem?.isStream ?? false)) {
      return _activeFolderTracks;
    }
    return (_currentItem?.isStream ?? false) ? _radioStations : _localTracks;
  }

  void _startCrossfadeIn() {
    _fadeInTimer?.cancel();
    final steps = max(8, (_crossfadeSeconds * 4).clamp(8, 24));
    int currentStep = 0;
    _fadeInTimer = Timer.periodic(const Duration(milliseconds: 120), (timer) {
      if (_disposed || !_isPlaying) {
        timer.cancel();
        _fadeInTimer = null;
        _crossfadeMultiplier = 1.0;
        return;
      }
      currentStep++;
      _crossfadeMultiplier =
          (0.15 + 0.85 * (currentStep / steps)).clamp(0.15, 1.0);
      _applyEffectiveVolume();
      if (currentStep >= steps) {
        timer.cancel();
        _fadeInTimer = null;
        _crossfadeMultiplier = 1.0;
        _applyEffectiveVolume();
      }
    });
  }

  void _stopScrubTimerInternal() {
    _scrubTimer?.cancel();
    _scrubTimer = null;
    _isContinuousScrubbing = false;
    _scrubStepCount = 0;
  }

  /// Starts continuous mechanical REW / FF tape scrubbing when holding down key.
  void startContinuousScrub({required bool forward}) {
    final item = _currentItem;
    if (item == null || item.isStream) return;
    _burstTimer?.cancel();
    _scrubTimer?.cancel();
    _isContinuousScrubbing = true;
    _scrubStepCount = 0;
    _transportMode =
        forward ? TapeTransportMode.fastForward : TapeTransportMode.rewind;
    _sfx.play(MechanicalSound.tapeWhir);
    notifyListeners();

    _scrubTimer = Timer.periodic(const Duration(milliseconds: 220), (_) {
      if (_disposed || !_isContinuousScrubbing) return;
      _scrubStepCount++;
      // Progressive acceleration just like a physical cassette deck flywheel
      final stepSec = _scrubStepCount > 8 ? 6 : 3;
      final delta = Duration(seconds: forward ? stepSec : -stepSec);
      final maxMs = max(0, _duration.inMilliseconds);
      final nextMs = (_position + delta).inMilliseconds.clamp(0, maxMs);
      _position = Duration(milliseconds: nextMs);
      if (_scrubStepCount % 2 == 0) {
        _sfx.play(MechanicalSound.tapeWhir);
      }
      notifyListeners();
    });
  }

  /// Finishes continuous mechanical REW / FF scrub and commits the new position.
  Future<void> stopContinuousScrub() async {
    if (!_isContinuousScrubbing) return;
    final target = _position;
    _stopScrubTimerInternal();
    _transportMode = _isPlaying
        ? TapeTransportMode.playing
        : (target > Duration.zero
            ? TapeTransportMode.paused
            : TapeTransportMode.stopped);
    await _sfx.play(MechanicalSound.buttonClick);
    await seek(target);
    notifyListeners();
  }

  Future<void> toggleGapless() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _gaplessEnabled = !_gaplessEnabled;
    await _storage.saveGapless(_gaplessEnabled);
    await _applyGaplessToPlayer();
    notifyListeners();
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    await _sfx.play(MechanicalSound.buttonClick);
    _crossfadeSeconds = seconds.clamp(0, 8);
    _crossfadeMultiplier = 1.0;
    _crossfadeAdvanceTriggered = false;
    await _storage.saveCrossfadeSeconds(_crossfadeSeconds);
    await _applyEffectiveVolume();
    notifyListeners();
  }

  /// Batch searches and saves synchronized `.lrc` lyrics from LRCLIB for local
  /// tracks that do not yet have sidecar, cached, or embedded lyrics.
  Future<void> batchFetchMissingLyrics({List<AudioItem>? targetTracks}) async {
    if (_isBatchFetchingLyrics) return;
    final candidates = (targetTracks ?? _localTracks)
        .where((t) => !t.isStream)
        .toList();
    if (candidates.isEmpty) {
      _statusMessage = 'No hay pistas locales en la biblioteca para buscar letras.';
      notifyListeners();
      return;
    }

    _isBatchFetchingLyrics = true;
    _cancelBatchLyricsRequested = false;
    _batchLyricsProcessed = 0;
    _batchLyricsTotal = candidates.length;
    _batchLyricsSaved = 0;
    notifyListeners();

    try {
      for (final track in candidates) {
        if (_disposed || _cancelBatchLyricsRequested) break;
        final alreadyHas = await _lyricsService.hasAnyOfflineLyrics(track);
        if (!alreadyHas) {
          try {
            final match = await _lyricsService.findBestOnlineMatch(track);
            if (match != null && !match.isEmpty) {
              final res = await _lyricsService.saveLyricsForItem(track, match);
              if (res.savedAnywhere) {
                _batchLyricsSaved++;
                if (_currentItem?.id == track.id) {
                  _currentLyrics = match;
                  _currentLyricsSaved = true;
                  _lyricsSaveNote = res.savedSidecarPath != null
                      ? 'Guardada en lote (.lrc/.txt + caché)'
                      : 'Guardada en lote en RetroTape';
                  if (_isPlaying || _transportMode == TapeTransportMode.paused) {
                    _syncNativeMedia();
                  }
                }
              }
            }
          } catch (_) {
            // Skip failed single track and continue batch cleanly.
          }
          // Polite pacing so LRCLIB public API stays happy
          await Future<void>.delayed(const Duration(milliseconds: 350));
        }
        _batchLyricsProcessed++;
        notifyListeners();
      }

      _statusMessage = _cancelBatchLyricsRequested
          ? 'Búsqueda en lote detenida: $_batchLyricsSaved letra(s) guardadas ($_batchLyricsProcessed/$_batchLyricsTotal).'
          : 'Lote completado: $_batchLyricsSaved letra(s) nuevas guardadas de $_batchLyricsTotal pista(s).';
    } finally {
      _isBatchFetchingLyrics = false;
      _cancelBatchLyricsRequested = false;
      notifyListeners();
    }
  }

  void cancelBatchFetchLyrics() {
    if (_isBatchFetchingLyrics) {
      _cancelBatchLyricsRequested = true;
      notifyListeners();
    }
  }

  Future<void> nextTrack({
    bool autoAdvance = false,
    bool fadeIn = false,
  }) async {
    // 1. Honor explicit Up-Next Queue first!
    if (_upNextQueue.isNotEmpty) {
      final queued = _upNextQueue.removeAt(0);
      await playItem(queued, playSfx: !autoAdvance, fadeIn: fadeIn);
      return;
    }

    final list = _activePlaybackList();
    if (list.isEmpty) return;

    int nextIndex;
    if (_shuffle && list.length > 1) {
      final rng = Random();
      final currentIdx = list.indexWhere((e) => e.id == _currentItem?.id);
      do {
        nextIndex = rng.nextInt(list.length);
      } while (nextIndex == currentIdx);
    } else {
      final currentIdx = list.indexWhere((e) => e.id == _currentItem?.id);
      nextIndex = currentIdx < 0 ? 0 : (currentIdx + 1) % list.length;
    }
    await playItem(
      list[nextIndex],
      playSfx: !autoAdvance,
      fadeIn: fadeIn,
    );
  }

  Future<void> previousTrack() async {
    final list = _activePlaybackList();
    if (list.isEmpty) return;
    final currentIdx = list.indexWhere((e) => e.id == _currentItem?.id);
    final prevIndex =
        currentIdx <= 0 ? list.length - 1 : (currentIdx - 1) % list.length;
    await playItem(list[prevIndex], playSfx: true);
  }

  Future<void> triggerEject() async {
    await _sfx.play(MechanicalSound.ejectTray);
    _isEjected = !_isEjected;
    if (_isEjected && _isPlaying) {
      _isPlaying = false;
      _transportMode = TapeTransportMode.paused;
      await _syncNativeMedia();
      await _player?.pause();
    }
    notifyListeners();
  }

  void closeTray() {
    if (_isEjected) {
      _isEjected = false;
      notifyListeners();
    }
  }

  Future<void> selectSkin(CassetteSkin skin) async {
    await _sfx.play(MechanicalSound.buttonClick);
    _currentSkin = skin;
    await _storage.saveSkinId(skin.id);
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      await _syncNativeMedia();
    }
    notifyListeners();
  }

  Future<void> cycleNextSkin() async {
    final idx = CassetteSkin.presets.indexWhere((s) => s.id == _currentSkin.id);
    final next = CassetteSkin.presets[(idx + 1) % CassetteSkin.presets.length];
    await selectSkin(next);
  }

  Future<void> flipSide() async {
    await _sfx.play(MechanicalSound.ejectTray);
    _isSideB = !_isSideB;
    final mix = activeMixtape;
    if (mix != null) {
      final sideTracks = resolveMixtapeSideTracks(mix, isSideB: _isSideB);
      if (sideTracks.isNotEmpty) {
        _statusMessage =
            'Mixtape "${mix.name}" — ${_isSideB ? "Lado B" : "Lado A"} (${sideTracks.length} pistas)';
        await playItem(sideTracks.first, playSfx: false);
        return;
      } else {
        _statusMessage =
            'Mixtape "${mix.name}": ${_isSideB ? "Lado B" : "Lado A"} está vacío.';
      }
    }
    notifyListeners();
  }

  // ---- Favorites, Mixtapes (Side A/B), Up-Next Queue & Radio-Browser ----

  Future<void> toggleFavorite(String trackId) async {
    await _sfx.play(MechanicalSound.buttonClick);
    final next = Set<String>.from(_favoriteIds);
    if (!next.add(trackId)) {
      next.remove(trackId);
    }
    _favoriteIds = next;
    await _storage.saveFavorites(_favoriteIds);
    _syncNativeCatalog();
    notifyListeners();
  }

  Future<void> playFavorites() async {
    final favs = favoriteTracks;
    if (favs.isEmpty) {
      _statusMessage = 'Marca canciones con ♥ para reproducir tus Favoritos.';
      notifyListeners();
      return;
    }
    _activeMixtapeId = null;
    _activeFolderLabel = null;
    _activeFolderTracks = const [];
    _playingFavoritesOnly = true;
    _statusMessage = 'Reproduciendo Favoritos (${favs.length} pistas)';
    await playItem(favs.first, playSfx: true);
  }

  /// Plays a specific folder (or search subset) keeping Next/Prev scoped to those tracks.
  Future<void> playFolderTracks({
    required String folderLabel,
    required List<AudioItem> tracks,
    AudioItem? startTrack,
    bool shuffled = false,
    bool playSfx = true,
  }) async {
    if (tracks.isEmpty) return;
    _activeMixtapeId = null;
    _playingFavoritesOnly = false;
    _activeFolderLabel = folderLabel;
    _activeFolderTracks = List<AudioItem>.unmodifiable(tracks);
    if (shuffled) {
      _shuffle = true;
      await _storage.saveShuffle(true);
    }
    final target = startTrack ??
        (shuffled ? tracks[Random().nextInt(tracks.length)] : tracks.first);
    _statusMessage = shuffled
        ? 'Reproduciendo carpeta "$folderLabel" en aleatorio (${tracks.length} pistas)'
        : 'Reproduciendo carpeta "$folderLabel" (${tracks.length} pistas)';
    await playItem(target, playSfx: playSfx);
  }

  void clearPlaybackContext() {
    _activeMixtapeId = null;
    _playingFavoritesOnly = false;
    _activeFolderLabel = null;
    _activeFolderTracks = const [];
  }

  Future<Mixtape> createMixtape({
    required String name,
    required String skinId,
    List<String> sideATrackIds = const [],
    List<String> sideBTrackIds = const [],
  }) async {
    await _sfx.play(MechanicalSound.buttonClick);
    final mix = Mixtape(
      id: 'mix_${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim().isEmpty ? 'Mi Mixtape' : name.trim(),
      skinId: skinId,
      sideATrackIds: List<String>.from(sideATrackIds),
      sideBTrackIds: List<String>.from(sideBTrackIds),
      createdAt: DateTime.now(),
    );
    _mixtapes = [mix, ..._mixtapes];
    await _storage.saveMixtapes(_mixtapes);
    _syncNativeCatalog();
    _statusMessage = 'Mixtape "${mix.name}" creada.';
    notifyListeners();
    return mix;
  }

  Future<void> deleteMixtape(String mixtapeId) async {
    await _sfx.play(MechanicalSound.buttonClick);
    if (_activeMixtapeId == mixtapeId) {
      _activeMixtapeId = null;
    }
    _mixtapes = _mixtapes.where((m) => m.id != mixtapeId).toList();
    await _storage.saveMixtapes(_mixtapes);
    _syncNativeCatalog();
    notifyListeners();
  }

  Future<void> addTrackToMixtape(
    String mixtapeId,
    String trackId, {
    bool toSideB = false,
  }) async {
    await _sfx.play(MechanicalSound.buttonClick);
    _mixtapes = _mixtapes.map((m) {
      if (m.id != mixtapeId) return m;
      if (toSideB) {
        if (m.sideBTrackIds.contains(trackId)) return m;
        return m.copyWith(sideBTrackIds: [...m.sideBTrackIds, trackId]);
      } else {
        if (m.sideATrackIds.contains(trackId)) return m;
        return m.copyWith(sideATrackIds: [...m.sideATrackIds, trackId]);
      }
    }).toList();
    await _storage.saveMixtapes(_mixtapes);
    _syncNativeCatalog();
    _statusMessage =
        'Pista añadida al ${toSideB ? "Lado B" : "Lado A"} del Mixtape.';
    notifyListeners();
  }

  Future<void> removeTrackFromMixtape(
    String mixtapeId,
    String trackId, {
    required bool fromSideB,
  }) async {
    await _sfx.play(MechanicalSound.buttonClick);
    _mixtapes = _mixtapes.map((m) {
      if (m.id != mixtapeId) return m;
      if (fromSideB) {
        return m.copyWith(
          sideBTrackIds:
              m.sideBTrackIds.where((id) => id != trackId).toList(),
        );
      }
      return m.copyWith(
        sideATrackIds: m.sideATrackIds.where((id) => id != trackId).toList(),
      );
    }).toList();
    await _storage.saveMixtapes(_mixtapes);
    _syncNativeCatalog();
    notifyListeners();
  }

  Future<void> playMixtape(Mixtape mixtape, {bool sideB = false}) async {
    final tracks = resolveMixtapeSideTracks(mixtape, isSideB: sideB);
    if (tracks.isEmpty) {
      _statusMessage =
          '"${mixtape.name}" no tiene pistas en el ${sideB ? "Lado B" : "Lado A"}.';
      notifyListeners();
      return;
    }
    _activeMixtapeId = mixtape.id;
    _playingFavoritesOnly = false;
    _activeFolderLabel = null;
    _activeFolderTracks = const [];
    _isSideB = sideB;
    _currentSkin = CassetteSkin.byId(mixtape.skinId);
    await _storage.saveSkinId(_currentSkin.id);
    _statusMessage =
        'Cargada cinta "${mixtape.name}" · ${sideB ? "Lado B" : "Lado A"} (${tracks.length} pistas)';
    await playItem(tracks.first, playSfx: true);
  }

  void enqueueNext(AudioItem item) {
    _sfx.play(MechanicalSound.buttonClick);
    _upNextQueue.insert(0, item);
    _statusMessage = '"${item.title}" sonará a continuación.';
    notifyListeners();
  }

  void enqueueEnd(AudioItem item) {
    _sfx.play(MechanicalSound.buttonClick);
    _upNextQueue.add(item);
    _statusMessage =
        '"${item.title}" añadida a la cola (${_upNextQueue.length}).';
    notifyListeners();
  }

  void removeFromQueue(int index) {
    if (index < 0 || index >= _upNextQueue.length) return;
    _sfx.play(MechanicalSound.buttonClick);
    _upNextQueue.removeAt(index);
    notifyListeners();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _upNextQueue.length) return;
    var target = newIndex;
    if (target > oldIndex) target -= 1;
    if (target < 0 || target >= _upNextQueue.length) return;
    final moved = _upNextQueue.removeAt(oldIndex);
    _upNextQueue.insert(target, moved);
    notifyListeners();
  }

  void clearQueue() {
    _sfx.play(MechanicalSound.buttonClick);
    _upNextQueue.clear();
    notifyListeners();
  }

  Future<void> playQueueItemAt(int index) async {
    if (index < 0 || index >= _upNextQueue.length) return;
    final item = _upNextQueue.removeAt(index);
    await playItem(item, playSfx: true);
  }

  Future<void> previewRadioBrowserStation(RadioBrowserStation station) async {
    final temp = AudioItem(
      id: 'rb_${station.stationUuid.isNotEmpty ? station.stationUuid : station.streamUrl.hashCode.abs()}',
      title: station.name,
      subtitle: station.subtitle,
      uri: station.streamUrl,
      isStream: true,
      preferredSkinId: _currentSkin.id,
      genre: station.inferredGenre,
    );
    clearPlaybackContext();
    await playItem(temp, playSfx: true);
  }

  Future<void> saveRadioBrowserStation(RadioBrowserStation station) async {
    final already = _radioStations.any((s) => s.uri == station.streamUrl);
    if (already) {
      _statusMessage = '"${station.name}" ya está en tus emisoras.';
      notifyListeners();
      return;
    }
    await addRadioStation(
      name: station.name,
      url: station.streamUrl,
      genre: station.inferredGenre,
      skinId: _currentSkin.id,
    );
  }

  Future<void> toggleRealAudioVu() async {
    await _sfx.play(MechanicalSound.buttonClick);
    if (!_mediaBridge.isAndroidSupported) {
      _realAudioVu = false;
      _statusMessage =
          'El VU reactivo por captura de audio está disponible en Android (en escritorio usa respuesta musical).';
      notifyListeners();
      return;
    }
    _realAudioVu = !_realAudioVu;
    await _storage.saveRealAudioVu(_realAudioVu);
    if (_realAudioVu) {
      final ok = await _mediaBridge.startAudioVisualizer();
      _visualizerRunning = ok;
      if (!ok) {
        _realAudioVu = false;
        await _storage.saveRealAudioVu(false);
        _statusMessage =
            'Concede el permiso de audio (solo para leer el nivel VU, nunca graba) y vuelve a activar VU Real.';
      } else {
        _statusMessage =
            'VU reactivo al audio real activado (se apaga automáticamente en pausa y segundo plano).';
      }
    } else {
      _visualizerRunning = false;
      liveAudioLevels.value = (0.0, 0.0);
      await _mediaBridge.stopAudioVisualizer();
    }
    notifyListeners();
  }

  Future<void> toggleSfx() async {
    _sfxEnabled = !_sfxEnabled;
    _sfx.enabled = _sfxEnabled;
    await _storage.saveSfxEnabled(_sfxEnabled);
    if (_sfxEnabled) {
      await _sfx.play(MechanicalSound.buttonClick);
    }
    notifyListeners();
  }

  Future<void> toggleVuMode() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _analogVu = !_analogVu;
    await _storage.saveAnalogVu(_analogVu);
    notifyListeners();
  }

  Future<void> toggleThemeMode() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _isDarkMode = !_isDarkMode;
    await _storage.saveDarkMode(_isDarkMode);
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _shuffle = !_shuffle;
    await _storage.saveShuffle(_shuffle);
    if (_isPlaying || _transportMode == TapeTransportMode.paused) {
      await _syncNativeMedia();
    }
    notifyListeners();
  }

  /// Enables shuffle mode and immediately starts playing a random local track
  /// (used by Android Auto "Reproducir todo aleatorio" and UI shortcuts).
  Future<void> playShuffledLibrary({bool playSfx = true}) async {
    if (_localTracks.isEmpty) return;
    _activeMixtapeId = null;
    _playingFavoritesOnly = false;
    _activeFolderLabel = null;
    _activeFolderTracks = const [];
    _shuffle = true;
    await _storage.saveShuffle(true);
    final pick = _localTracks[Random().nextInt(_localTracks.length)];
    await playItem(pick, playSfx: playSfx);
  }

  /// Enables shuffle mode and immediately starts playing a random favorite track.
  Future<void> playShuffledFavorites({bool playSfx = true}) async {
    final favs = favoriteTracks;
    if (favs.isEmpty) return;
    _activeMixtapeId = null;
    _activeFolderLabel = null;
    _activeFolderTracks = const [];
    _playingFavoritesOnly = true;
    _shuffle = true;
    await _storage.saveShuffle(true);
    final pick = favs[Random().nextInt(favs.length)];
    await playItem(pick, playSfx: playSfx);
  }

  Future<void> toggleRepeatOne() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _repeatOne = !_repeatOne;
    await _storage.saveRepeatOne(_repeatOne);
    notifyListeners();
  }

  // ---- Equalizer, Tape FX & Sleep Timer ----

  Future<void> toggleEqualizer() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _afBypassedForSession = false;
    _equalizer = _equalizer.copyWith(enabled: !_equalizer.enabled);
    await _storage.saveEqualizer(_equalizer);
    await _applyEqualizerToPlayer();
    notifyListeners();
  }

  Future<void> selectEqualizerPreset(String presetId) async {
    final preset = EqualizerPreset.byId(presetId);
    if (preset == null) return;
    await _sfx.play(MechanicalSound.buttonClick);
    _afBypassedForSession = false;
    _equalizer = _equalizer.copyWith(
      enabled: true,
      presetId: preset.id,
      bands: List<double>.from(preset.gains),
      warmTapeMode: preset.warmTape,
    );
    await _storage.saveEqualizer(_equalizer);
    await _applyEqualizerToPlayer();
    notifyListeners();
  }

  Future<void> setEqualizerBand(int index, double gainDb) async {
    if (index < 0 || index >= 10) return;
    _afBypassedForSession = false;
    final nextBands = List<double>.from(_equalizer.bands);
    nextBands[index] = gainDb.clamp(-12.0, 12.0);
    _equalizer = _equalizer.copyWith(
      enabled: true,
      presetId: 'custom',
      bands: nextBands,
    );
    notifyListeners();
    await _applyEqualizerToPlayer();
    await _storage.saveEqualizer(_equalizer);
  }

  Future<void> setEqualizerPreamp(double preampDb) async {
    _afBypassedForSession = false;
    _equalizer = _equalizer.copyWith(
      enabled: true,
      preampDb: preampDb.clamp(-6.0, 6.0),
    );
    notifyListeners();
    await _applyEqualizerToPlayer();
    await _storage.saveEqualizer(_equalizer);
  }

  Future<void> toggleWarmTapeMode() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _afBypassedForSession = false;
    _equalizer = _equalizer.copyWith(warmTapeMode: !_equalizer.warmTapeMode);
    await _storage.saveEqualizer(_equalizer);
    await _applyEqualizerToPlayer();
    notifyListeners();
  }

  Future<void> toggleNormalizeLoudness() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _equalizer = _equalizer.copyWith(
      normalizeLoudness: !_equalizer.normalizeLoudness,
    );
    await _storage.saveEqualizer(_equalizer);
    await _applyEqualizerToPlayer();
    notifyListeners();
  }

  Future<void> resetEqualizer() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _afBypassedForSession = false;
    _equalizer = const EqualizerSettings();
    await _storage.saveEqualizer(_equalizer);
    await _applyEqualizerToPlayer(forceClear: true);
    notifyListeners();
  }

  Future<void> toggleIgnoreShortAudio() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _ignoreShortAudio = !_ignoreShortAudio;
    await _storage.saveIgnoreShortAudio(_ignoreShortAudio);
    notifyListeners();
    if (_libraryFolders.isNotEmpty) {
      await rescanLibrary();
    }
  }

  void setSleepTimer(Duration duration) {
    _sfx.play(MechanicalSound.buttonClick);
    _sleepTimer?.cancel();
    _stopAfterCurrentTrack = false;
    _sleepFadeMultiplier = 1.0;
    _applyEffectiveVolume();

    if (duration <= Duration.zero) {
      _sleepTimerRemaining = null;
      _selectedSleepMinutes = null;
      notifyListeners();
      return;
    }

    _sleepTimerRemaining = duration;
    _selectedSleepMinutes = duration.inMinutes;
    _statusMessage =
        'Temporizador de apagado: ${duration.inMinutes} min (con fade-out suave).';
    notifyListeners();

    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      final rem = _sleepTimerRemaining;
      if (rem == null) {
        _sleepTimer?.cancel();
        return;
      }
      final next = rem - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        _sleepTimer?.cancel();
        _sleepTimerRemaining = null;
        _selectedSleepMinutes = null;
        _sleepFadeMultiplier = 1.0;
        await stop(playSfx: true);
        await _applyEffectiveVolume();
        _statusMessage = 'Temporizador completado: reproducción detenida.';
        notifyListeners();
      } else {
        _sleepTimerRemaining = next;
        // Smooth 10-second fade-out right before sleep timer finishes
        if (next.inSeconds <= 10) {
          _sleepFadeMultiplier = (next.inSeconds / 10.0).clamp(0.05, 1.0);
          await _applyEffectiveVolume();
        }
        if (_isAppInForeground) {
          notifyListeners();
        }
      }
    });
  }

  void toggleStopAfterCurrentTrack() {
    _sfx.play(MechanicalSound.buttonClick);
    _sleepTimer?.cancel();
    _sleepTimerRemaining = null;
    _selectedSleepMinutes = null;
    _sleepFadeMultiplier = 1.0;
    _applyEffectiveVolume();
    _stopAfterCurrentTrack = !_stopAfterCurrentTrack;
    _statusMessage = _stopAfterCurrentTrack
        ? 'La reproducción se detendrá al terminar esta canción.'
        : null;
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sfx.play(MechanicalSound.buttonClick);
    _sleepTimer?.cancel();
    _sleepTimerRemaining = null;
    _selectedSleepMinutes = null;
    _stopAfterCurrentTrack = false;
    _sleepFadeMultiplier = 1.0;
    _applyEffectiveVolume();
    notifyListeners();
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 100.0);
    notifyListeners();
    await _applyEffectiveVolume();
    await _storage.saveVolume(_volume);
  }

  void clearStatusMessage() {
    _statusMessage = null;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _persistCurrentPositionNow();
    _burstTimer?.cancel();
    _scrubTimer?.cancel();
    _fadeInTimer?.cancel();
    _sleepTimer?.cancel();
    _mediaBridge.stopAudioVisualizer();
    liveAudioLevels.dispose();
    for (final sub in _subs) {
      sub.cancel();
    }
    _mediaBridge.dispose();
    _player?.dispose();
    _sfx.dispose();
    super.dispose();
  }
}
