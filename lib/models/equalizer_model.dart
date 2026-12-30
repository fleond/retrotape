import 'dart:math';

class EqualizerPreset {
  final String id;
  final String name;
  final List<double> gains; // 10 bands in dB (-12..+12)
  final bool warmTape;

  const EqualizerPreset({
    required this.id,
    required this.name,
    required this.gains,
    this.warmTape = false,
  });

  static const List<int> bandFrequencies = [
    31,
    62,
    125,
    250,
    500,
    1000,
    2000,
    4000,
    8000,
    16000,
  ];

  static const List<String> bandLabels = [
    '31',
    '62',
    '125',
    '250',
    '500',
    '1k',
    '2k',
    '4k',
    '8k',
    '16k',
  ];

  static const List<EqualizerPreset> builtIn = [
    EqualizerPreset(
      id: 'flat',
      name: 'Flat',
      gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    ),
    EqualizerPreset(
      id: 'rock',
      name: 'Rock',
      gains: [4.5, 3.5, 1.5, -0.5, -1.5, 0.5, 2.5, 3.5, 4.0, 3.0],
    ),
    EqualizerPreset(
      id: 'metal',
      name: 'Metal',
      gains: [5.5, 4.5, 2.0, -1.5, -3.0, -1.0, 2.5, 4.5, 5.0, 4.0],
    ),
    EqualizerPreset(
      id: 'warm_tape',
      name: 'Cinta XLII',
      gains: [2.5, 3.0, 2.0, 1.0, 0.0, -0.5, -0.5, -1.5, -2.5, -3.5],
      warmTape: true,
    ),
    EqualizerPreset(
      id: 'bass_boost',
      name: 'Bass Boost',
      gains: [7.0, 6.0, 4.5, 2.0, 0.0, 0.0, 0.0, 0.5, 1.0, 1.0],
    ),
    EqualizerPreset(
      id: 'vocals',
      name: 'Voces',
      gains: [-2.0, -1.5, -0.5, 1.5, 3.5, 4.5, 3.5, 1.5, 0.0, -1.0],
    ),
    EqualizerPreset(
      id: 'jazz',
      name: 'Jazz / Club',
      gains: [3.0, 2.0, 1.0, 2.0, -1.0, -1.0, 0.5, 2.0, 3.0, 3.5],
    ),
    EqualizerPreset(
      id: 'synthwave',
      name: '80s Synth',
      gains: [5.0, 4.0, 1.0, -1.0, -0.5, 1.5, 3.0, 4.0, 5.5, 4.5],
    ),
  ];

  static EqualizerPreset? byId(String id) {
    for (final p in builtIn) {
      if (p.id == id) return p;
    }
    return null;
  }
}

class EqualizerSettings {
  final bool enabled;
  final String presetId;
  final List<double> bands; // length 10, each -12.0..12.0 dB
  final double preampDb; // -6.0..6.0 dB
  final bool warmTapeMode;
  final bool normalizeLoudness;

  const EqualizerSettings({
    this.enabled = false,
    this.presetId = 'flat',
    this.bands = const [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    this.preampDb = 0.0,
    this.warmTapeMode = false,
    this.normalizeLoudness = false,
  });

  bool get hasAnyActiveAudioEffect =>
      enabled || warmTapeMode || normalizeLoudness;

  EqualizerSettings copyWith({
    bool? enabled,
    String? presetId,
    List<double>? bands,
    double? preampDb,
    bool? warmTapeMode,
    bool? normalizeLoudness,
  }) {
    return EqualizerSettings(
      enabled: enabled ?? this.enabled,
      presetId: presetId ?? this.presetId,
      bands: bands ?? List<double>.from(this.bands),
      preampDb: (preampDb ?? this.preampDb).clamp(-6.0, 6.0),
      warmTapeMode: warmTapeMode ?? this.warmTapeMode,
      normalizeLoudness: normalizeLoudness ?? this.normalizeLoudness,
    );
  }

  /// Linear gain multiplier derived from [preampDb] when the equalizer is enabled.
  /// Applied natively via `libmpv` `volume` (with `volume-max=200`) instead of FFmpeg's
  /// `volume` lavfi filter, which is stripped out of minimal Windows/Android `media_kit_libs_audio` builds.
  double get preampGainMultiplier {
    if (!enabled || preampDb.abs() < 0.05) return 1.0;
    return pow(10.0, preampDb.clamp(-6.0, 6.0) / 20.0).toDouble();
  }

  /// Builds a cross-platform `libmpv` audio filter chain using ONLY filters guaranteed
  /// to exist in minimal `media_kit_libs_audio` builds across Windows, Android & Linux:
  /// - Prepends mpv's built-in `format=floatp` converter so 16/24-bit PCM/WAV/FLAC
  ///   audio enters `equalizer` without needing FFmpeg's stripped `aresample` filter.
  /// - Uses `equalizer` peaking biquads for both the 10-band EQ and Analog Tape / Dolby B
  ///   warmth contour (replacing missing `bass` / `treble` filters).
  /// - Preamp is applied via native `libmpv` volume (`preampGainMultiplier`) and loudness
  ///   normalization via native `libmpv` ReplayGain (`replaygain=track`), avoiding missing
  ///   `volume` / `dynaudnorm` filters that caused `Audio filter initialized failed!` on Windows.
  /// Returns an empty string when bypassed so audio stays bit-transparent at 0% DSP overhead.
  String buildMpvAudioFilter() {
    final filters = <String>[];

    if (enabled) {
      for (int i = 0;
          i < EqualizerPreset.bandFrequencies.length && i < bands.length;
          i++) {
        final gain = bands[i].clamp(-12.0, 12.0);
        if (gain.abs() >= 0.15) {
          final freq = EqualizerPreset.bandFrequencies[i];
          filters.add('equalizer=f=$freq:t=q:w=1.41:g=${gain.toStringAsFixed(1)}');
        }
      }
    }

    if (warmTapeMode) {
      // Classic analog magnetic tape / Dolby B warmth contour implemented with
      // universally-supported `equalizer` biquads: rich 95 Hz body & silky 10 kHz roll-off
      filters.add('equalizer=f=95:t=q:w=0.9:g=2.4');
      filters.add('equalizer=f=10000:t=q:w=0.7:g=-2.2');
    }

    if (filters.isEmpty) return '';
    return 'format=floatp,lavfi=[${filters.join(',')}]';
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'presetId': presetId,
        'bands': bands,
        'preampDb': preampDb,
        'warmTapeMode': warmTapeMode,
        'normalizeLoudness': normalizeLoudness,
      };

  factory EqualizerSettings.fromJson(Map<String, dynamic> json) {
    final rawBands = (json['bands'] as List<dynamic>?)
            ?.whereType<num>()
            .map((n) => n.toDouble().clamp(-12.0, 12.0))
            .toList() ??
        const <double>[];
    final normalizedBands = List<double>.generate(
      10,
      (i) => i < rawBands.length ? rawBands[i] : 0.0,
    );
    return EqualizerSettings(
      enabled: json['enabled'] as bool? ?? false,
      presetId: json['presetId'] as String? ?? 'flat',
      bands: normalizedBands,
      preampDb:
          ((json['preampDb'] as num?)?.toDouble() ?? 0.0).clamp(-6.0, 6.0),
      warmTapeMode: json['warmTapeMode'] as bool? ?? false,
      normalizeLoudness: json['normalizeLoudness'] as bool? ?? false,
    );
  }
}
