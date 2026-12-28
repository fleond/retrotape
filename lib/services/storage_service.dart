import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/audio_item.dart';
import '../models/equalizer_model.dart';
import '../models/lyrics_model.dart';
import '../models/mixtape_model.dart';

class StorageService {
  static const _kLocalTracks = 'retrotape_local_tracks_v1';
  static const _kLibraryFolders = 'retrotape_library_folders_v1';
  static const _kRadioStations = 'retrotape_radio_stations_v1';
  static const _kDeletedStationIds = 'retrotape_deleted_station_ids_v1';
  static const _kSkinId = 'retrotape_skin_id_v1';
  static const _kSfxEnabled = 'retrotape_sfx_enabled_v1';
  static const _kAnalogVu = 'retrotape_analog_vu_v1';
  static const _kRealAudioVu = 'retrotape_real_audio_vu_v1';
  static const _kDarkMode = 'retrotape_dark_mode_v1';
  static const _kLockScreenLyrics = 'retrotape_lockscreen_lyrics_v1';
  static const _kLyricsTranslationMode = 'retrotape_lyrics_translation_mode_v1';
  static const _kEqualizer = 'retrotape_equalizer_v1';
  static const _kGapless = 'retrotape_gapless_v1';
  static const _kCrossfadeSec = 'retrotape_crossfade_sec_v1';
  static const _kIgnoreShortAudio = 'retrotape_ignore_short_audio_v1';
  static const _kFavorites = 'retrotape_favorites_v1';
  static const _kMixtapes = 'retrotape_mixtapes_v1';
  static const _kLastTrackId = 'retrotape_last_track_id_v1';
  static const _kLastTrackUri = 'retrotape_last_track_uri_v1';
  static const _kLastPositionMs = 'retrotape_last_position_ms_v1';
  static const _kShuffle = 'retrotape_shuffle_v1';
  static const _kRepeatOne = 'retrotape_repeat_one_v1';
  static const _kVolume = 'retrotape_volume_v1';

  Future<List<AudioItem>> loadLocalTracks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kLocalTracks);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .whereType<Map<String, dynamic>>()
          .map(AudioItem.fromJson)
          .where((item) => item.uri.isNotEmpty)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveLocalTracks(List<AudioItem> tracks) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(tracks.map((e) => e.toJson()).toList());
    await prefs.setString(_kLocalTracks, encoded);
  }

  Future<List<String>> loadLibraryFolders() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_kLibraryFolders) ?? [];
  }

  Future<void> saveLibraryFolders(List<String> folders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kLibraryFolders, folders);
  }

  /// Loads saved radio stations and merges in newly added default Rock/Metal
  /// stations (unless the user explicitly deleted them).
  Future<List<AudioItem>> loadRadioStations() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kRadioStations);
    final deletedIds = (prefs.getStringList(_kDeletedStationIds) ?? []).toSet();

    if (raw == null || raw.isEmpty) {
      return AudioItem.defaultStations
          .where((s) => !deletedIds.contains(s.id))
          .toList();
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final saved = list
          .whereType<Map<String, dynamic>>()
          .map(AudioItem.fromJson)
          .where((item) => item.uri.isNotEmpty)
          .toList();

      final savedIds = saved.map((s) => s.id).toSet();
      final merged = <AudioItem>[
        ...saved,
        for (final def in AudioItem.defaultStations)
          if (!savedIds.contains(def.id) && !deletedIds.contains(def.id)) def,
      ];

      // Backfill genre for stations saved in v1.0.0 before genre existed
      final defaultsById = {
        for (final d in AudioItem.defaultStations) d.id: d,
      };
      return merged.map((s) {
        final def = defaultsById[s.id];
        if (def != null && (s.genre.isEmpty || s.genre == 'General')) {
          return s.copyWith(genre: def.genre);
        }
        return s;
      }).toList();
    } catch (_) {
      return List<AudioItem>.from(AudioItem.defaultStations);
    }
  }

  Future<void> saveRadioStations(List<AudioItem> stations) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(stations.map((e) => e.toJson()).toList());
    await prefs.setString(_kRadioStations, encoded);
  }

  Future<void> markStationDeleted(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final current = (prefs.getStringList(_kDeletedStationIds) ?? []).toSet();
    current.add(id);
    await prefs.setStringList(_kDeletedStationIds, current.toList());
  }

  Future<String> loadSkinId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kSkinId) ?? 'maxell_chrome';
  }

  Future<void> saveSkinId(String skinId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kSkinId, skinId);
  }

  Future<bool> loadSfxEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kSfxEnabled) ?? true;
  }

  Future<void> saveSfxEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kSfxEnabled, enabled);
  }

  Future<bool> loadAnalogVu() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kAnalogVu) ?? true;
  }

  Future<void> saveAnalogVu(bool analog) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAnalogVu, analog);
  }

  Future<bool> loadDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kDarkMode) ?? true;
  }

  Future<void> saveDarkMode(bool darkMode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kDarkMode, darkMode);
  }

  Future<bool> loadLockScreenLyrics() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kLockScreenLyrics) ?? true;
  }

  Future<void> saveLockScreenLyrics(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLockScreenLyrics, enabled);
  }

  Future<double> loadVolume() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getDouble(_kVolume) ?? 85.0).clamp(0.0, 100.0);
  }

  Future<void> saveVolume(double volume) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kVolume, volume.clamp(0.0, 100.0));
  }

  Future<String?> loadLastTrackId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastTrackId);
  }

  Future<String?> loadLastTrackUri() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kLastTrackUri);
  }

  Future<void> saveLastTrack(String id, String uri) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLastTrackId, id);
    await prefs.setString(_kLastTrackUri, uri);
  }

  Future<int> loadLastPositionMs() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_kLastPositionMs) ?? 0;
  }

  Future<void> saveLastPositionMs(int positionMs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLastPositionMs, positionMs < 0 ? 0 : positionMs);
  }

  Future<bool> loadShuffle() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kShuffle) ?? false;
  }

  Future<void> saveShuffle(bool shuffle) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kShuffle, shuffle);
  }

  Future<bool> loadRepeatOne() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kRepeatOne) ?? false;
  }

  Future<void> saveRepeatOne(bool repeatOne) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kRepeatOne, repeatOne);
  }

  Future<EqualizerSettings> loadEqualizer() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kEqualizer);
    if (raw == null || raw.isEmpty) return const EqualizerSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return EqualizerSettings.fromJson(decoded);
      }
      return const EqualizerSettings();
    } catch (_) {
      return const EqualizerSettings();
    }
  }

  Future<void> saveEqualizer(EqualizerSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kEqualizer, jsonEncode(settings.toJson()));
  }

  Future<bool> loadIgnoreShortAudio() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kIgnoreShortAudio) ?? true;
  }

  Future<void> saveIgnoreShortAudio(bool ignore) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kIgnoreShortAudio, ignore);
  }

  Future<bool> loadRealAudioVu() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kRealAudioVu) ?? false;
  }

  Future<void> saveRealAudioVu(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kRealAudioVu, enabled);
  }

  Future<Set<String>> loadFavorites() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_kFavorites) ?? const <String>[]).toSet();
  }

  Future<void> saveFavorites(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kFavorites, ids.toList());
  }

  Future<List<Mixtape>> loadMixtapes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kMixtapes);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(Mixtape.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveMixtapes(List<Mixtape> mixtapes) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(mixtapes.map((m) => m.toJson()).toList());
    await prefs.setString(_kMixtapes, encoded);
  }

  Future<bool> loadGapless() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kGapless) ?? true;
  }

  Future<void> saveGapless(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kGapless, enabled);
  }

  Future<int> loadCrossfadeSeconds() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getInt(_kCrossfadeSec) ?? 0).clamp(0, 8);
  }

  Future<void> saveCrossfadeSeconds(int seconds) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kCrossfadeSec, seconds.clamp(0, 8));
  }

  Future<LyricsTranslationMode> loadLyricsTranslationMode() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_kLyricsTranslationMode) ?? 0;
    if (idx < 0 || idx >= LyricsTranslationMode.values.length) {
      return LyricsTranslationMode.off;
    }
    return LyricsTranslationMode.values[idx];
  }

  Future<void> saveLyricsTranslationMode(LyricsTranslationMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kLyricsTranslationMode, mode.index);
  }
}
