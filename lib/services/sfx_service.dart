import 'package:media_kit/media_kit.dart';

enum MechanicalSound {
  playClunk('asset:///assets/sfx/play_clunk.wav'),
  stopSnap('asset:///assets/sfx/stop_snap.wav'),
  ejectTray('asset:///assets/sfx/eject_tray.wav'),
  buttonClick('asset:///assets/sfx/button_click.wav'),
  tapeWhir('asset:///assets/sfx/tape_whir.wav');

  final String assetUri;
  const MechanicalSound(this.assetUri);
}

class SfxService {
  Player? _sfxPlayer;
  bool enabled = true;
  final bool _enableAudioEngine;

  SfxService({bool enableAudioEngine = true})
      : _enableAudioEngine = enableAudioEngine;

  Player? _ensurePlayer() {
    if (!_enableAudioEngine || !enabled) return null;
    if (_sfxPlayer != null) return _sfxPlayer;
    try {
      _sfxPlayer = Player();
      _sfxPlayer?.setVolume(72.0);
    } catch (_) {
      _sfxPlayer = null;
    }
    return _sfxPlayer;
  }

  Future<void> play(MechanicalSound sound) async {
    if (!enabled || !_enableAudioEngine) return;
    final player = _ensurePlayer();
    if (player == null) return;
    try {
      await player.open(Media(sound.assetUri), play: true);
    } catch (_) {
      // Non-fatal: keep main audio playback uninterrupted.
    }
  }

  Future<void> dispose() async {
    try {
      await _sfxPlayer?.dispose();
    } catch (_) {}
  }
}
