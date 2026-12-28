import 'dart:io';
import 'package:flutter/material.dart';
import '../models/lyrics_model.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';

/// Distraction-free Fullscreen Retro Karaoke Mode with large auto-centering
/// synchronized lyrics, skin-tinted accents, live font sizing (A-/A+),
/// sync offset controls, and full bottom transport controls.
class KaraokeScreen extends StatefulWidget {
  final AudioController controller;

  const KaraokeScreen({
    super.key,
    required this.controller,
  });

  @override
  State<KaraokeScreen> createState() => _KaraokeScreenState();
}

class _KaraokeScreenState extends State<KaraokeScreen> {
  final ScrollController _scrollCtrl = ScrollController();
  double _baseFontSize = 22.0;
  int _lastActiveIdx = -1;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    final lyrics = widget.controller.currentLyrics;
    if (lyrics == null || !lyrics.hasSynced) return;
    final idx = lyrics.activeIndexAt(
      widget.controller.position,
      offset: Duration(milliseconds: widget.controller.lyricsOffsetMs),
    );
    if (idx != _lastActiveIdx && idx >= 0) {
      _lastActiveIdx = idx;
      _scrollToActive(idx);
    }
  }

  void _scrollToActive(int index) {
    if (!_scrollCtrl.hasClients) return;
    final approxLineHeight = _baseFontSize * 2.55;
    final viewport = _scrollCtrl.position.viewportDimension;
    final target = (index * approxLineHeight - viewport * 0.36).clamp(
      0.0,
      _scrollCtrl.position.maxScrollExtent,
    );
    _scrollCtrl.animateTo(
      target,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
    );
  }

  String _formatDuration(Duration d) {
    final total = d.inSeconds.clamp(0, 359999);
    final m = (total ~/ 60).toString().padLeft(2, '0');
    final s = (total % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final c = RetroThemeColors.of(ctrl.isDarkMode);
        final skin = ctrl.currentSkin;
        final item = ctrl.currentItem;
        final lyrics = ctrl.currentLyrics;
        final isStream = item?.isStream ?? false;
        final coverPath = item?.coverArtPath;
        final hasCover = coverPath != null &&
            coverPath.isNotEmpty &&
            File(coverPath).existsSync();

        final activeIdx = (lyrics != null && lyrics.hasSynced)
            ? lyrics.activeIndexAt(
                ctrl.position,
                offset: Duration(milliseconds: ctrl.lyricsOffsetMs),
              )
            : -1;

        final maxMs = ctrl.duration.inMilliseconds > 0
            ? ctrl.duration.inMilliseconds.toDouble()
            : 1.0;
        final posMs = ctrl.position.inMilliseconds.toDouble().clamp(0.0, maxMs);
        final offsetSec = (ctrl.lyricsOffsetMs / 1000.0).toStringAsFixed(1);

        return Scaffold(
          backgroundColor: c.scaffoldBg,
          body: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.35),
                radius: 1.25,
                colors: [
                  skin.labelAccent.withValues(alpha: c.isDark ? 0.22 : 0.14),
                  c.chassisMid,
                  c.scaffoldBg,
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Top header bar: Cover + Track Info + Font Size + Close
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: skin.shellPrimary,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: skin.labelAccent,
                              width: 1.4,
                            ),
                          ),
                          child: hasCover
                              ? ClipRRect(
                                  borderRadius: BorderRadius.circular(8.5),
                                  child: Image.file(
                                    File(coverPath),
                                    fit: BoxFit.cover,
                                    cacheWidth: 132,
                                  ),
                                )
                              : Icon(
                                  Icons.mic_external_on_rounded,
                                  color: skin.labelAccent,
                                  size: 22,
                                ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ctrl.translationMode !=
                                            LyricsTranslationMode.off &&
                                        ctrl.translatedTrackTitle.isNotEmpty &&
                                        ctrl.translatedTrackTitle
                                                .toLowerCase() !=
                                            (item?.title ?? '').toLowerCase()
                                    ? '${item?.title ?? "MODO KARAOKE"} · ${ctrl.translatedTrackTitle}'
                                    : (item?.title ?? 'MODO KARAOKE'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              Text(
                                ctrl.effectiveDisplaySubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Spanish Translation Toggle (OFF -> Bilingüe -> Solo ES)
                        GestureDetector(
                          onTap: ctrl.isTranslatingLyrics
                              ? null
                              : ctrl.cycleTranslationMode,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: ctrl.translationMode !=
                                      LyricsTranslationMode.off
                                  ? c.accent.withValues(alpha: 0.2)
                                  : c.surfaceInput,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: ctrl.translationMode !=
                                        LyricsTranslationMode.off
                                    ? c.accent
                                    : c.surfaceBorder,
                              ),
                            ),
                            child: ctrl.isTranslatingLyrics
                                ? SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.accent,
                                    ),
                                  )
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.translate_rounded,
                                        size: 13,
                                        color: ctrl.translationMode !=
                                                LyricsTranslationMode.off
                                            ? c.accent
                                            : c.textSecondary,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        switch (ctrl.translationMode) {
                                          LyricsTranslationMode.off => 'ES',
                                          LyricsTranslationMode.bilingual =>
                                            'BI',
                                          LyricsTranslationMode.spanishOnly =>
                                            'ES!',
                                        },
                                        style: TextStyle(
                                          color: ctrl.translationMode !=
                                                  LyricsTranslationMode.off
                                              ? c.accent
                                              : c.textSecondary,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                        // Font size controls A- / A+
                        IconButton(
                          tooltip: 'Reducir letra',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () => _baseFontSize =
                                (_baseFontSize - 2.0).clamp(16.0, 32.0),
                          ),
                          icon: Text(
                            'A-',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Aumentar letra',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => setState(
                            () => _baseFontSize =
                                (_baseFontSize + 2.0).clamp(16.0, 32.0),
                          ),
                          icon: Text(
                            'A+',
                            style: TextStyle(
                              color: c.accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Salir del modo Karaoke',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Sync offset ribbon when synced lyrics are loaded
                  if (lyrics != null && lyrics.hasSynced && !isStream)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _KaraokePill(
                            label: '-0.5s',
                            colors: c,
                            onTap: () => ctrl.adjustLyricsOffset(-500),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: ctrl.resetLyricsOffset,
                            child: Text(
                              'SYNC ${ctrl.lyricsOffsetMs >= 0 ? "+" : ""}${offsetSec}s',
                              style: TextStyle(
                                color: c.secondaryAccent,
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _KaraokePill(
                            label: '+0.5s',
                            colors: c,
                            onTap: () => ctrl.adjustLyricsOffset(500),
                          ),
                        ],
                      ),
                    ),

                  // Main Fullscreen Lyrics Stage
                  Expanded(
                    child: (lyrics == null || lyrics.isEmpty)
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.lyrics_outlined,
                                    size: 56,
                                    color: c.textMuted,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'Sin letra cargada para esta pista',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Busca automáticamente en LRCLIB o usa la descarga en lote desde la pestaña LETRAS.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: c.textMuted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  if (item != null)
                                    FilledButton.icon(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: c.accent,
                                        foregroundColor: c.isDark
                                            ? const Color(0xFF141519)
                                            : Colors.white,
                                      ),
                                      onPressed: ctrl.isLoadingLyrics
                                          ? null
                                          : () async {
                                              await ctrl.batchFetchMissingLyrics(
                                                targetTracks: [item],
                                              );
                                            },
                                      icon: const Icon(
                                        Icons.auto_awesome_rounded,
                                        size: 18,
                                      ),
                                      label: const Text(
                                        'Buscar y guardar letra ahora',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          )
                        : lyrics.hasSynced
                            ? ListView.builder(
                                controller: _scrollCtrl,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 56,
                                ),
                                itemCount: lyrics.syncedLines.length,
                                itemBuilder: (context, idx) {
                                  final line = lyrics.syncedLines[idx];
                                  final isCurrent = idx == activeIdx;
                                  final isPast =
                                      activeIdx >= 0 && idx < activeIdx;

                                  return GestureDetector(
                                    onTap: isStream
                                        ? null
                                        : () => ctrl.seek(line.timestamp),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 240),
                                      curve: Curves.easeOutCubic,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 11,
                                      ),
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isCurrent
                                            ? c.accent.withValues(
                                                alpha: c.isDark ? 0.16 : 0.12,
                                              )
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(14),
                                        border: isCurrent
                                            ? Border.all(
                                                color: c.accent
                                                    .withValues(alpha: 0.55),
                                              )
                                            : null,
                                      ),
                                      child: Builder(
                                        builder: (_) {
                                          final es =
                                              lyrics.translatedLineAt(idx);
                                          final mode = ctrl.translationMode;
                                          final showEsOnly = mode ==
                                                  LyricsTranslationMode
                                                      .spanishOnly &&
                                              es != null;
                                          final showBilingual = mode ==
                                                  LyricsTranslationMode
                                                      .bilingual &&
                                              es != null &&
                                              es.toLowerCase() !=
                                                  line.text
                                                      .trim()
                                                      .toLowerCase();

                                          return Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                showEsOnly ? es : line.text,
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: isCurrent
                                                      ? (c.isDark
                                                          ? const Color(
                                                              0xFFFFE599)
                                                          : c.accent)
                                                      : (isPast
                                                          ? c.textMuted
                                                              .withValues(
                                                              alpha: 0.55,
                                                            )
                                                          : c.textPrimary
                                                              .withValues(
                                                              alpha: 0.78,
                                                            )),
                                                  fontSize: isCurrent
                                                      ? _baseFontSize + 4.0
                                                      : _baseFontSize - 2.0,
                                                  fontWeight: isCurrent
                                                      ? FontWeight.w900
                                                      : FontWeight.w600,
                                                  height: 1.32,
                                                  shadows: isCurrent && c.isDark
                                                      ? [
                                                          Shadow(
                                                            color: c.accent
                                                                .withValues(
                                                              alpha: 0.5,
                                                            ),
                                                            blurRadius: 14,
                                                          ),
                                                        ]
                                                      : null,
                                                ),
                                              ),
                                              if (showBilingual)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                    top: 4,
                                                  ),
                                                  child: Text(
                                                    es,
                                                    textAlign: TextAlign.center,
                                                    style: TextStyle(
                                                      color: isCurrent
                                                          ? c.secondaryAccent
                                                          : c.textSecondary
                                                              .withValues(
                                                              alpha: isPast
                                                                  ? 0.45
                                                                  : 0.78,
                                                            ),
                                                      fontSize: isCurrent
                                                          ? _baseFontSize - 2.0
                                                          : _baseFontSize - 6.0,
                                                      fontWeight: isCurrent
                                                          ? FontWeight.w800
                                                          : FontWeight.w500,
                                                      fontStyle:
                                                          FontStyle.italic,
                                                      height: 1.28,
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                  );
                                },
                              )
                            : SingleChildScrollView(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 20,
                                ),
                                child: SelectableText(
                                  ctrl.translationMode !=
                                              LyricsTranslationMode.off &&
                                          lyrics.translatedPlainLyrics
                                              .trim()
                                              .isNotEmpty
                                      ? (ctrl.translationMode ==
                                              LyricsTranslationMode.spanishOnly
                                          ? lyrics.translatedPlainLyrics
                                          : '${lyrics.translatedPlainLyrics}\n\n——— ORIGINAL ———\n\n${lyrics.plainLyrics}')
                                      : lyrics.plainLyrics,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: _baseFontSize - 2.0,
                                    fontWeight: FontWeight.w600,
                                    height: 1.65,
                                  ),
                                ),
                              ),
                  ),

                  // Bottom Playback Bar
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                    decoration: BoxDecoration(
                      color: c.surfaceCard.withValues(alpha: 0.92),
                      border: Border(top: BorderSide(color: c.surfaceBorder)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Text(
                              _formatDuration(ctrl.position),
                              style: TextStyle(
                                color: c.accent,
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 4,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 6.5,
                                  ),
                                  activeTrackColor: c.accent,
                                  inactiveTrackColor: c.surfaceBorder,
                                  thumbColor: c.accentGlow,
                                ),
                                child: Slider(
                                  value: isStream ? 0.5 : posMs,
                                  min: 0.0,
                                  max: isStream ? 1.0 : maxMs,
                                  onChanged: isStream
                                      ? null
                                      : (v) => ctrl.seek(
                                            Duration(milliseconds: v.round()),
                                          ),
                                ),
                              ),
                            ),
                            Text(
                              isStream
                                  ? 'FM'
                                  : _formatDuration(ctrl.duration),
                              style: TextStyle(
                                color: c.textMuted,
                                fontFamily: 'monospace',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: ctrl.previousTrack,
                              icon: Icon(
                                Icons.skip_previous_rounded,
                                color: c.textPrimary,
                                size: 30,
                              ),
                            ),
                            const SizedBox(width: 14),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                shape: const CircleBorder(),
                                padding: const EdgeInsets.all(14),
                                backgroundColor: c.accent,
                                foregroundColor: c.isDark
                                    ? const Color(0xFF141519)
                                    : Colors.white,
                              ),
                              onPressed: ctrl.togglePlayPause,
                              child: Icon(
                                ctrl.isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                size: 30,
                              ),
                            ),
                            const SizedBox(width: 14),
                            IconButton(
                              onPressed: ctrl.nextTrack,
                              icon: Icon(
                                Icons.skip_next_rounded,
                                color: c.textPrimary,
                                size: 30,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KaraokePill extends StatelessWidget {
  final String label;
  final RetroThemeColors colors;
  final VoidCallback onTap;

  const _KaraokePill({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colors.surfaceInput,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.surfaceBorder),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: colors.textPrimary,
            fontFamily: 'monospace',
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
