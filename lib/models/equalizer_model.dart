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

  /// Builds a cross-platform `libmpv` `lavfi=[...]` FFmpeg audio filter chain.
  /// Returns an empty string when bypassed so audio stays bit-transparent at 0% DSP overhead.
  String buildMpvAudioFilter() {
    final filters = <String>[];

    if (enabled) {
      if (preampDb.abs() >= 0.1) {
        filters.add('volume=${preampDb.toStringAsFixed(1)}dB');
      }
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
      // Classic analog magnetic tape / Dolby B warmth contour: rich 95 Hz body & silky 10 kHz roll-off
      filters.add('bass=g=2.4:f=95:t=q:w=0.9');
      filters.add('treble=g=-2.2:f=10000:t=q:w=0.7');
    }

    if (normalizeLoudness) {
      // Real-time zero-latency loudness normalizer (works smoothly on local tracks and radio streams)
      filters.add('dynaudnorm=f=150:g=15:p=0.92');
    }

    if (filters.isEmpty) return '';
    return 'lavfi=[${filters.join(',')}]';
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
