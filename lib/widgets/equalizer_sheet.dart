import 'package:flutter/material.dart';
import '../models/equalizer_model.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';

/// Vintage Hi-Fi 10-Band Graphic Equalizer + Analog Tape Effects + Sleep Timer sheet.
class EqualizerSheet extends StatelessWidget {
  final AudioController controller;

  const EqualizerSheet({
    super.key,
    required this.controller,
  });

  String _formatCountdown(Duration d) {
    final total = d.inSeconds.clamp(0, 86400);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final eq = controller.equalizer;
        final c = RetroThemeColors.of(controller.isDarkMode);
        final sleepRem = controller.sleepTimerRemaining;
        final stopAfterTrack = controller.stopAfterCurrentTrack;

        return Container(
          decoration: BoxDecoration(
            color: c.surfaceCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            border: Border.all(color: c.surfaceBorder, width: 1.4),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 24,
                offset: Offset(0, -6),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: c.textMuted.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Header: Title + EQ Master Toggle + Reset
                  Row(
                    children: [
                      Icon(Icons.equalizer_rounded, color: c.accent, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ECUALIZADOR HI-FI & CINTA',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                            Text(
                              '10 bandas reales (libmpv DSP) · Dolby B · Temporizador',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: controller.resetEqualizer,
                        style: TextButton.styleFrom(
                          foregroundColor: c.textSecondary,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text(
                          'Reset',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Switch(
                        value: eq.enabled,
                        activeThumbColor: c.accent,
                        onChanged: (_) => controller.toggleEqualizer(),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Presets scrollable bar
                  SizedBox(
                    height: 34,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: EqualizerPreset.builtIn.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, idx) {
                        final preset = EqualizerPreset.builtIn[idx];
                        final selected = eq.presetId == preset.id && eq.enabled;
                        return GestureDetector(
                          onTap: () =>
                              controller.selectEqualizerPreset(preset.id),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? c.accent.withValues(alpha: 0.2)
                                  : c.surfaceInput,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected ? c.accent : c.surfaceBorder,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                preset.name,
                                style: TextStyle(
                                  color:
                                      selected ? c.accent : c.textSecondary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 12),

                  // 10-Band Vertical Graphic Equalizer Bay
                  Container(
                    padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                    decoration: BoxDecoration(
                      color: c.isDark
                          ? const Color(0xFF0C0F14)
                          : const Color(0xFFE5EAF2),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.surfaceBorder),
                    ),
                    child: Opacity(
                      opacity: eq.enabled ? 1.0 : 0.45,
                      child: SizedBox(
                        height: 175,
                        child: Row(
                          children: List.generate(10, (idx) {
                            final gain = eq.bands[idx];
                            return Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    '${gain >= 0 ? "+" : ""}${gain.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      color: gain.abs() > 0.2 && eq.enabled
                                          ? c.accent
                                          : c.textMuted,
                                      fontFamily: 'monospace',
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Expanded(
                                    child: RotatedBox(
                                      quarterTurns: 3,
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 3.2,
                                          thumbShape:
                                              const RoundSliderThumbShape(
                                            enabledThumbRadius: 6.5,
                                          ),
                                          overlayShape:
                                              const RoundSliderOverlayShape(
                                            overlayRadius: 12,
                                          ),
                                          activeTrackColor: c.accent,
                                          inactiveTrackColor: c.surfaceBorder,
                                          thumbColor: eq.enabled
                                              ? c.accentGlow
                                              : c.textMuted,
                                        ),
                                        child: Slider(
                                          value: gain.clamp(-12.0, 12.0),
                                          min: -12.0,
                                          max: 12.0,
                                          divisions: 48,
                                          onChanged: (v) => controller
                                              .setEqualizerBand(idx, v),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    EqualizerPreset.bandLabels[idx],
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontFamily: 'monospace',
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Preamp row
                  Row(
                    children: [
                      Text(
                        'PREAMP',
                        style: TextStyle(
                          color: c.textMuted,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 4,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7,
                            ),
                            activeTrackColor: c.accent,
                            inactiveTrackColor: c.surfaceBorder,
                            thumbColor: c.accentGlow,
                          ),
                          child: Slider(
                            value: eq.preampDb.clamp(-6.0, 6.0),
                            min: -6.0,
                            max: 6.0,
                            divisions: 24,
                            onChanged: eq.enabled
                                ? controller.setEqualizerPreamp
                                : null,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: Text(
                          '${eq.preampDb >= 0 ? "+" : ""}${eq.preampDb.toStringAsFixed(1)} dB',
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  // Analog Tape Warmth (Dolby B) & Volume Normalization toggles
                  Row(
                    children: [
                      Expanded(
                        child: _FeatureToggleCard(
                          icon: Icons.album_rounded,
                          title: 'Cinta Analógica',
                          subtitle: 'Calidez Dolby B',
                          active: eq.warmTapeMode,
                          colors: c,
                          onTap: controller.toggleWarmTapeMode,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _FeatureToggleCard(
                          icon: Icons.graphic_eq_rounded,
                          title: 'Normalizar',
                          subtitle: 'ReplayGain nativo',
                          active: eq.normalizeLoudness,
                          colors: c,
                          onTap: controller.toggleNormalizeLoudness,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  // Real Audio-Reactive VU Meter toggle (Android Visualizer with 0% background cost)
                  _FeatureToggleCard(
                    icon: Icons.speed_rounded,
                    title: 'Medidor VU Reactivo al Audio Real',
                    subtitle: controller.realAudioVu
                        ? 'Activo: agujas responden al audio real (Android)'
                        : 'Opcional: usa nivel real del audio (nunca graba voz)',
                    active: controller.realAudioVu,
                    colors: c,
                    onTap: controller.toggleRealAudioVu,
                  ),

                  const SizedBox(height: 14),
                  Divider(color: c.surfaceBorder, height: 1),
                  const SizedBox(height: 12),

                  // Gapless Playback + Smooth Crossfade (0-8s)
                  Row(
                    children: [
                      Icon(
                        Icons.all_inclusive_rounded,
                        color: (controller.gaplessEnabled ||
                                controller.crossfadeSeconds > 0)
                            ? c.accent
                            : c.textMuted,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'TRANSICIONES (GAPLESS & CROSSFADE)',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: controller.toggleGapless,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: controller.gaplessEnabled
                                ? c.secondaryAccent.withValues(alpha: 0.18)
                                : c.surfaceInput,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: controller.gaplessEnabled
                                  ? c.secondaryAccent
                                  : c.surfaceBorder,
                            ),
                          ),
                          child: Text(
                            controller.gaplessEnabled
                                ? 'GAPLESS ON'
                                : 'GAPLESS OFF',
                            style: TextStyle(
                              color: controller.gaplessEnabled
                                  ? c.secondaryAccent
                                  : c.textMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final sec in const [0, 2, 4, 6, 8])
                        _SleepChip(
                          label: sec == 0 ? 'Crossfade Off' : '${sec}s fade',
                          selected: controller.crossfadeSeconds == sec,
                          colors: c,
                          onTap: () => controller.setCrossfadeSeconds(sec),
                        ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  Divider(color: c.surfaceBorder, height: 1),
                  const SizedBox(height: 12),

                  // Sleep Timer with smooth 10s fade-out
                  Row(
                    children: [
                      Icon(
                        Icons.bedtime_rounded,
                        color: controller.isSleepTimerActive
                            ? c.accent
                            : c.textMuted,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'TEMPORIZADOR DE APAGADO (FADE-OUT)',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      if (sleepRem != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: c.accent),
                          ),
                          child: Text(
                            _formatCountdown(sleepRem),
                            style: TextStyle(
                              color: c.accent,
                              fontFamily: 'monospace',
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        )
                      else if (stopAfterTrack)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: c.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: c.accent),
                          ),
                          child: Text(
                            'FIN DE PISTA',
                            style: TextStyle(
                              color: c.accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 8),

                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _SleepChip(
                        label: 'Off',
                        selected: !controller.isSleepTimerActive,
                        colors: c,
                        onTap: controller.cancelSleepTimer,
                      ),
                      for (final mins in const [15, 30, 45, 60])
                        _SleepChip(
                          label: '$mins min',
                          selected: sleepRem != null &&
                              (sleepRem.inMinutes + 1) <= mins &&
                              sleepRem.inMinutes >= mins - 15 &&
                              controller.selectedSleepMinutes == mins,
                          colors: c,
                          onTap: () => controller
                              .setSleepTimer(Duration(minutes: mins)),
                        ),
                      _SleepChip(
                        label: 'Fin de pista',
                        selected: stopAfterTrack,
                        colors: c,
                        onTap: controller.toggleStopAfterCurrentTrack,
                      ),
                    ],
                  ),

                  if (controller.supportsHomeScreenWidget) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: controller.ignoringBatteryOptimizations
                            ? c.secondaryAccent.withValues(alpha: 0.12)
                            : c.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: controller.ignoringBatteryOptimizations
                              ? c.secondaryAccent.withValues(alpha: 0.55)
                              : c.accent.withValues(alpha: 0.65),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            controller.ignoringBatteryOptimizations
                                ? Icons.battery_charging_full_rounded
                                : Icons.battery_alert_rounded,
                            color: controller.ignoringBatteryOptimizations
                                ? c.secondaryAccent
                                : c.accent,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  controller.ignoringBatteryOptimizations
                                      ? 'Segundo plano protegido (Sin restricciones)'
                                      : 'Android puede cerrar la app en 2º plano',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  controller.ignoringBatteryOptimizations
                                      ? 'Motor solo-audio + modo pantalla apagada activos.'
                                      : 'Activa "Sin restricciones" para evitar que Android corte la música.',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!controller.ignoringBatteryOptimizations) ...[
                            const SizedBox(width: 8),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: c.accent,
                                foregroundColor: c.isDark
                                    ? const Color(0xFF141519)
                                    : Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed:
                                  controller.requestDisableBatteryOptimization,
                              child: const Text(
                                'Permitir',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _FeatureToggleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool active;
  final RetroThemeColors colors;
  final VoidCallback onTap;

  const _FeatureToggleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.active,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: active
              ? colors.accent.withValues(alpha: colors.isDark ? 0.16 : 0.12)
              : colors.surfaceInput,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? colors.accent : colors.surfaceBorder,
            width: active ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: active ? colors.accent : colors.textMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? colors.accent : colors.textMuted,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SleepChip extends StatelessWidget {
  final String label;
  final bool selected;
  final RetroThemeColors colors;
  final VoidCallback onTap;

  const _SleepChip({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: selected
              ? colors.accent.withValues(alpha: 0.2)
              : colors.surfaceInput,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? colors.accent : colors.surfaceBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? colors.accent : colors.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
