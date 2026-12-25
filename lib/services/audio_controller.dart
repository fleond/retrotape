import 'dart:async';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit/media_kit.dart';
import '../models/audio_item.dart';
import '../models/cassette_skin.dart';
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
  final bool _enableAudioEngine;
  Player? _player;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _burstTimer;

  List<AudioItem> _localTracks = [];
  List<AudioItem> _radioStations = List<AudioItem>.from(AudioItem.defaultStations);
  AudioItem? _currentItem;

  CassetteSkin _currentSkin = CassetteSkin.presets.first;
  bool _isSideB = false;
  bool _sfxEnabled = true;
  bool _analogVu = true;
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
    bool enableAudioEngine = true,
  })  : _storage = storage ?? StorageService(),
        _enableAudioEngine = enableAudioEngine,
        _sfx = sfx ?? SfxService(enableAudioEngine: enableAudioEngine) {
    if (_enableAudioEngine) {
      _initPlayer();
    }
    _hydrate();
  }

  // Getters
  List<AudioItem> get localTracks => List.unmodifiable(_localTracks);
  List<AudioItem> get radioStations => List.unmodifiable(_radioStations);
  AudioItem? get currentItem => _currentItem;
  CassetteSkin get currentSkin => _currentSkin;
  bool get isSideB => _isSideB;
  bool get sfxEnabled => _sfxEnabled;
  bool get analogVu => _analogVu;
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
        notifyListeners();
      }));

      _subs.add(player.stream.buffering.listen((buffering) {
        _isBuffering = buffering;
        notifyListeners();
      }));

      _subs.add(player.stream.position.listen((pos) {
        _position = pos;
        notifyListeners();
      }));

      _subs.add(player.stream.duration.listen((dur) {
        _duration = dur;
        notifyListeners();
      }));

      _subs.add(player.stream.completed.listen((completed) {
        if (completed && _currentItem != null && !_currentItem!.isStream) {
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
      _radioStations = await _storage.loadRadioStations();
      final skinId = await _storage.loadSkinId();
      _currentSkin = CassetteSkin.byId(skinId);
      _sfxEnabled = await _storage.loadSfxEnabled();
      _sfx.enabled = _sfxEnabled;
      _analogVu = await _storage.loadAnalogVu();
      _volume = await _storage.loadVolume();
      await _player?.setVolume(_volume);
      if (_currentItem == null && _localTracks.isNotEmpty) {
        _currentItem = _localTracks.first;
      } else if (_currentItem == null && _radioStations.isNotEmpty) {
        _currentItem = _radioStations.first;
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> pickLocalAudioFiles() async {
    await _sfx.play(MechanicalSound.buttonClick);
    try {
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
        final cleanTitle = _prettyFileName(file.name);
        final ext = (file.extension ?? 'AUDIO').toUpperCase();
        added.add(
          AudioItem(
            id: '${DateTime.now().microsecondsSinceEpoch}_${added.length}',
            title: cleanTitle,
            subtitle: 'Archivo local · $ext',
            uri: path,
            isStream: false,
            preferredSkinId: _currentSkin.id,
          ),
        );
      }

      if (added.isNotEmpty) {
        _localTracks = [..._localTracks, ...added];
        await _storage.saveLocalTracks(_localTracks);
        _statusMessage = '${added.length} pista(s) añadidas al mixtape';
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

  String _prettyFileName(String rawName) {
    final dot = rawName.lastIndexOf('.');
    final base = dot > 0 ? rawName.substring(0, dot) : rawName;
    return base.replaceAll('_', ' ').trim();
  }

  Future<void> removeLocalTrack(String id) async {
    await _sfx.play(MechanicalSound.buttonClick);
    final wasCurrent = _currentItem?.id == id;
    _localTracks = _localTracks.where((t) => t.id != id).toList();
    await _storage.saveLocalTracks(_localTracks);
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
    final station = AudioItem(
      id: 'radio_${DateTime.now().microsecondsSinceEpoch}',
      title: name.trim(),
      subtitle: genre.trim().isEmpty ? 'Emisora online' : genre.trim(),
      uri: trimmedUrl,
      isStream: true,
      preferredSkinId: skinId,
    );
    _radioStations = [station, ..._radioStations];
    await _storage.saveRadioStations(_radioStations);
    _statusMessage = 'Emisora "${station.title}" guardada';
    await playItem(station, playSfx: true);
  }

  Future<void> removeRadioStation(String id) async {
    await _sfx.play(MechanicalSound.buttonClick);
    final wasCurrent = _currentItem?.id == id;
    _radioStations = _radioStations.where((s) => s.id != id).toList();
    await _storage.saveRadioStations(_radioStations);
    if (wasCurrent) {
      await stop(playSfx: false);
      _currentItem = _radioStations.isNotEmpty ? _radioStations.first : null;
    }
    notifyListeners();
  }

  Future<void> playItem(AudioItem item, {bool playSfx = true}) async {
    _currentItem = item;
    _isEjected = false;
    _statusMessage = null;
    if (item.preferredSkinId != null) {
      _currentSkin = CassetteSkin.byId(item.preferredSkinId!);
      _storage.saveSkinId(_currentSkin.id);
    }
    _position = Duration.zero;
    _duration = Duration.zero;
    _transportMode = TapeTransportMode.playing;
    notifyListeners();

    if (playSfx) {
      await _sfx.play(MechanicalSound.playClunk);
    }

    if (_player != null) {
      try {
        await _player!.open(Media(item.uri), play: true);
        await _player!.setVolume(_volume);
      } catch (e) {
        _statusMessage = 'Error al abrir audio: $e';
        _transportMode = TapeTransportMode.stopped;
        _isPlaying = false;
        notifyListeners();
      }
    } else {
      _isPlaying = true;
      notifyListeners();
    }
  }

  Future<void> playOrResume() async {
    if (_currentItem == null) {
      if (_localTracks.isNotEmpty) {
        await playItem(_localTracks.first);
      } else if (_radioStations.isNotEmpty) {
        await playItem(_radioStations.first);
      } else {
        await _sfx.play(MechanicalSound.buttonClick);
        _statusMessage = 'Añade música local o elige una emisora online';
        notifyListeners();
      }
      return;
    }

    await _sfx.play(MechanicalSound.playClunk);
    _isEjected = false;
    _statusMessage = null;

    if (_transportMode == TapeTransportMode.stopped) {
      await playItem(_currentItem!, playSfx: false);
    } else {
      _transportMode = TapeTransportMode.playing;
      _isPlaying = true;
      notifyListeners();
      await _player?.play();
    }
  }

  Future<void> pause() async {
    if (!_isPlaying && _transportMode == TapeTransportMode.paused) {
      await playOrResume();
      return;
    }
    await _sfx.play(MechanicalSound.buttonClick);
    _transportMode = TapeTransportMode.paused;
    _isPlaying = false;
    notifyListeners();
    await _player?.pause();
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pause();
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
    _position = Duration.zero;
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
    notifyListeners();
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

  Future<void> toggleShuffle() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _shuffle = !_shuffle;
    notifyListeners();
  }

  Future<void> toggleRepeatOne() async {
    await _sfx.play(MechanicalSound.buttonClick);
    _repeatOne = !_repeatOne;
    notifyListeners();
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 100.0);
    notifyListeners();
    await _player?.setVolume(_volume);
    await _storage.saveVolume(_volume);
  }

  void clearStatusMessage() {
    _statusMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _burstTimer?.cancel();
    for (final sub in _subs) {
      sub.cancel();
    }
    _player?.dispose();
    _sfx.dispose();
    super.dispose();
  }
}
