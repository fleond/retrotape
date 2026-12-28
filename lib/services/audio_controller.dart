import 'dart:async';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import '../models/audio_item.dart';
import '../models/cassette_skin.dart';
import '../models/equalizer_model.dart';
import '../models/lyrics_model.dart';
import 'library_scanner.dart';
import 'lyrics_service.dart';
import 'permission_service.dart';
import 'retro_audio_handler.dart';
import 'sfx_service.dart';
import 'storage_service.dart';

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
  final NativeMediaBridge _mediaBridge;
  final bool _enableAudioEngine;
  Player? _player;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _burstTimer;
  Timer? _sleepTimer;
  Duration? _sleepTimerRemaining;
  int? _selectedSleepMinutes;
  bool _stopAfterCurrentTrack = false;
  double _sleepFadeMultiplier = 1.0;

  EqualizerSettings _equalizer = const EqualizerSettings();
  bool _ignoreShortAudio = true;

  DateTime _lastMediaSync = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastUiPositionNotify = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastPositionSaved = DateTime.fromMillisecondsSinceEpoch(0);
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
    NativeMediaBridge? mediaBridge,
    bool enableAudioEngine = true,
    String? initialStatusMessage,
  })  : _storage = storage ?? StorageService(),
        _scanner = scanner ?? LibraryScanner(),
        _permissions = permissions ?? PermissionService(),
        _lyricsService = lyricsService ?? LyricsService(),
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
    _mediaBridge.onDuck = () => _setDucked(true);
    _mediaBridge.onUnduck = () => _setDucked(false);
    _mediaBridge.onPlayMediaId = (mediaId) async {
      final all = [..._localTracks, ..._radioStations];
      for (final item in all) {
        if (item.id == mediaId) {
          await playItem(item, playSfx: false);
          return;
        }
      }
    };
  }

  Future<void> _setDucked(bool ducked) async {
    if (_isDucked == ducked) return;
    _isDucked = ducked;
    await _applyEffectiveVolume();
  }

  Future<void> _applyEffectiveVolume() async {
    final duckMult = _isDucked ? 0.25 : 1.0;
    final targetVol =
        (_volume * duckMult * _sleepFadeMultiplier).clamp(0.0, 100.0);
    await _player?.setVolume(targetVol);
  }

  Future<void> _applyEqualizerToPlayer() async {
    final player = _player;
    if (player == null) return;
    final platform = player.platform;
    if (platform is NativePlayer) {
      try {
        await platform.setProperty('af', _equalizer.buildMpvAudioFilter());
      } catch (_) {}
    }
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
    return lyrics.syncedLines[idx].text.trim();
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
      lyricLine: activeLine,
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
    );
  }

  void setAppInForeground(bool foreground) {
    if (_isAppInForeground == foreground) return;
    _isAppInForeground = foreground;
    if (!foreground) {
      _persistCurrentPositionNow();
    } else {
      _lastUiPositionNotify = DateTime.now();
      notifyListeners();
    }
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
  String? get lyricsError => _lyricsError;
  int get lyricsOffsetMs => _lyricsOffsetMs;

  CassetteSkin get currentSkin => _currentSkin;
  bool get isSideB => _isSideB;
  bool get sfxEnabled => _sfxEnabled;
  bool get analogVu => _analogVu;
  bool get isDarkMode => _isDarkMode;
  bool get lockScreenLyrics => _lockScreenLyrics;
  bool get supportsHomeScreenWidget => _mediaBridge.isAndroidSupported;
  EqualizerSettings get equalizer => _equalizer;
  bool get ignoreShortAudio => _ignoreShortAudio;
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
      final player = Player();
      _player = player;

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
        _syncNativeMedia();
        notifyListeners();
      }));

      _subs.add(player.stream.buffering.listen((buffering) {
        _isBuffering = buffering;
        _syncNativeMedia();
        notifyListeners();
      }));

      _subs.add(player.stream.position.listen((pos) {
        _position = pos;
        final activeLine = _currentActiveLyricLine();
        final lyricChanged = activeLine != _lastSentLyricLine;
        final now = DateTime.now();

        // Only push native IPC when live lyric changes or on a slow 15s progress
        // cadence (MediaSession extrapolates seekbar position natively; widget
        // animates via ViewFlipper with zero IPC).
        if (_isPlaying &&
            (lyricChanged ||
                (!(_currentItem?.isStream ?? true) &&
                    now.difference(_lastMediaSync).inSeconds >= 15))) {
          _lastSentLyricLine = activeLine;
          _lastMediaSync = now;
          _syncNativeMedia();
        }

        // Persist playback position every 5 seconds for local files so closing
        // the app resumes the exact song & timestamp.
        if (_isPlaying &&
            !(_currentItem?.isStream ?? true) &&
            now.difference(_lastPositionSaved).inSeconds >= 5) {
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
        if (err.isNotEmpty) {
          _statusMessage = 'Error de reproducción: $err';
          notifyListeners();
        }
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
      _equalizer = await _storage.loadEqualizer();
      _ignoreShortAudio = await _storage.loadIgnoreShortAudio();
      _shuffle = await _storage.loadShuffle();
      _repeatOne = await _storage.loadRepeatOne();
      _volume = await _storage.loadVolume();
      await _applyEffectiveVolume();
      await _applyEqualizerToPlayer();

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
    _lyricsSearchResults = [];
    _lyricsError = null;
    _lyricsOffsetMs = 0;
    notifyListeners();

    final sidecar = await _lyricsService.loadLocalSidecarLrc(item);
    if (_currentItem?.id != item.id) return;
    if (sidecar != null) {
      _currentLyrics = sidecar;
      _currentLyricsSaved = true;
      _lyricsSaveNote = 'Cargada desde ${sidecar.source}';
      if (_isPlaying || _transportMode == TapeTransportMode.paused) {
        _syncNativeMedia();
      }
      notifyListeners();
      return;
    }

    final cached = await _lyricsService.loadCachedLyricsForItem(item);
    if (_currentItem?.id != item.id) return;
    if (cached != null) {
      _currentLyrics = cached;
      _currentLyricsSaved = true;
      _lyricsSaveNote = 'Guardada en memoria de RetroTape';
      if (_isPlaying || _transportMode == TapeTransportMode.paused) {
        _syncNativeMedia();
      }
      notifyListeners();
      return;
    }

    final embedded = await _lyricsService.loadEmbeddedLyrics(item);
    if (_currentItem?.id != item.id) return;
    if (embedded != null) {
      _currentLyrics = embedded;
      _currentLyricsSaved = true;
      _lyricsSaveNote = 'Cargada desde ${embedded.source}';
      if (_isPlaying || _transportMode == TapeTransportMode.paused) {
        _syncNativeMedia();
      }
      notifyListeners();
    }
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
  }) async {
    await _ensureNotificationPermission();
    await _mediaBridge.requestAudioFocus();
    _isDucked = false;
    _currentItem = item;
    _isEjected = false;
    _statusMessage = null;
    _pendingResumePosition = Duration.zero;
    if (item.preferredSkinId != null) {
      _currentSkin = CassetteSkin.byId(item.preferredSkinId!);
      _storage.saveSkinId(_currentSkin.id);
    }
    final initialPos =
        (!item.isStream && startAt != null && startAt > Duration.zero)
            ? startAt
            : Duration.zero;
    _position = initialPos;
    _duration = Duration.zero;
    _pendingSeekAfterOpen = initialPos > Duration.zero ? initialPos : null;
    _lastSentLyricLine = '';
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
    _transportMode = TapeTransportMode.stopped;
    _isPlaying = false;
    _isBuffering = false;
    _isDucked = false;
    _position = Duration.zero;
    _pendingResumePosition = Duration.zero;
    _pendingSeekAfterOpen = null;
    _lastSentLyricLine = '';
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

  Future<void> nextTrack({bool autoAdvance = false}) async {
    final list =
        (_currentItem?.isStream ?? false) ? _radioStations : _localTracks;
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
    await playItem(list[nextIndex], playSfx: !autoAdvance);
  }

  Future<void> previousTrack() async {
    final list =
        (_currentItem?.isStream ?? false) ? _radioStations : _localTracks;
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
    notifyListeners();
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
    _equalizer = _equalizer.copyWith(enabled: !_equalizer.enabled);
    await _storage.saveEqualizer(_equalizer);
    await _applyEqualizerToPlayer();
    notifyListeners();
  }

  Future<void> selectEqualizerPreset(String presetId) async {
    final preset = EqualizerPreset.byId(presetId);
    if (preset == null) return;
    await _sfx.play(MechanicalSound.buttonClick);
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
    _equalizer = const EqualizerSettings();
    await _storage.saveEqualizer(_equalizer);
    await _applyEqualizerToPlayer();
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
    _sleepTimer?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _mediaBridge.dispose();
    _player?.dispose();
    _sfx.dispose();
    super.dispose();
  }
}
