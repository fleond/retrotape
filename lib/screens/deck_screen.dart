import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/lyrics_model.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';
import '../widgets/cassette_widget.dart';
import '../widgets/equalizer_sheet.dart';
import '../widgets/library_panel.dart';
import '../widgets/transport_deck.dart';
import '../widgets/vu_meter_widget.dart';
import 'karaoke_screen.dart';
import 'walkman_screen.dart';

class DeckScreen extends StatefulWidget {
  final AudioController controller;

  const DeckScreen({
    super.key,
    required this.controller,
  });

  @override
  State<DeckScreen> createState() => _DeckScreenState();
}

class _DeckScreenState extends State<DeckScreen> {
  final FocusNode _focusNode = FocusNode();
  int _desktopPanelTab = 0;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _openMobileDrawer({int initialTab = 0}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.45,
          maxChildSize: 0.94,
          expand: false,
          builder: (_, __) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: LibraryPanel(
                controller: widget.controller,
                initialTabIndex: initialTab,
                onItemSelected: () {
                  widget.controller.closeTray();
                  if (Navigator.of(ctx).canPop()) {
                    Navigator.of(ctx).pop();
                  }
                },
              ),
            );
          },
        );
      },
    ).whenComplete(() => widget.controller.closeTray());
  }

  void _openLyrics({required bool isWide}) {
    if (isWide) {
      setState(() => _desktopPanelTab = 3);
    } else {
      _openMobileDrawer(initialTab: 3);
    }
  }

  void _openWalkmanMode() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) =>
            WalkmanScreen(controller: widget.controller),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  void _openEqualizerSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EqualizerSheet(controller: widget.controller),
    );
  }

  void _openKaraokeMode() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) =>
            KaraokeScreen(controller: widget.controller),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 359999);
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String _tapeCounter(Duration d) {
    final count = (d.inSeconds * 2) % 10000;
    return count.toString().padLeft(4, '0');
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    // Hardware media keys work globally even while typing in a search box
    if (key == LogicalKeyboardKey.mediaPlayPause) {
      widget.controller.togglePlayPause();
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.mediaStop) {
      widget.controller.stop();
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.mediaTrackNext) {
      widget.controller.nextTrack();
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.mediaTrackPrevious) {
      widget.controller.previousTrack();
      return KeyEventResult.handled;
    }

    // Never hijack Space or Arrow keys when the user is typing in ANY TextField
    // (library search, mixtape search, lyrics search, or dialogs)!
    final primaryFocus = FocusManager.instance.primaryFocus;
    final focusCtx = primaryFocus?.context;
    final isTyping = focusCtx != null &&
        (focusCtx.widget is EditableText ||
            focusCtx.findAncestorWidgetOfExactType<EditableText>() != null);
    if (isTyping) {
      return KeyEventResult.ignored;
    }

    if (key == LogicalKeyboardKey.space) {
      widget.controller.togglePlayPause();
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      widget.controller.fastForwardBurst();
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      widget.controller.rewindBurst();
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.arrowUp) {
      widget.controller.setVolume(widget.controller.volume + 5);
      return KeyEventResult.handled;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      widget.controller.setVolume(widget.controller.volume - 5);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final colors = RetroThemeColors.of(ctrl.isDarkMode);

        return Focus(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _handleKeyEvent,
          child: Scaffold(
            backgroundColor: colors.scaffoldBg,
            body: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.chassisTop,
                    colors.chassisMid,
                    colors.chassisBottom,
                  ],
                ),
              ),
              child: SafeArea(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 860;
                    if (isWide) {
                      final fitHeight = constraints.maxHeight >= 480;
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              flex: 11,
                              child: fitHeight
                                  ? _buildMainDeck(
                                      ctrl: ctrl,
                                      colors: colors,
                                      isWide: true,
                                      fitHeight: true,
                                    )
                                  : SingleChildScrollView(
                                      child: _buildMainDeck(
                                        ctrl: ctrl,
                                        colors: colors,
                                        isWide: true,
                                        fitHeight: false,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 9,
                              child: LibraryPanel(
                                controller: ctrl,
                                initialTabIndex: _desktopPanelTab,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
                      child: _buildMainDeck(
                        ctrl: ctrl,
                        colors: colors,
                        isWide: false,
                        fitHeight: false,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainDeck({
    required AudioController ctrl,
    required RetroThemeColors colors,
    required bool isWide,
    required bool fitHeight,
  }) {
    final item = ctrl.currentItem;
    final isStream = item?.isStream ?? false;
    final hasLyrics =
        ctrl.currentLyrics != null && !ctrl.currentLyrics!.isEmpty;

    String? liveLyricLine;
    String? liveTranslatedLine;
    if (ctrl.currentLyrics != null && ctrl.currentLyrics!.hasSynced) {
      final idx = ctrl.currentLyrics!.activeIndexAt(
        ctrl.position,
        offset: Duration(milliseconds: ctrl.lyricsOffsetMs),
      );
      if (idx >= 0 && idx < ctrl.currentLyrics!.syncedLines.length) {
        liveLyricLine = ctrl.currentLyrics!.syncedLines[idx].text;
        liveTranslatedLine = ctrl.currentActiveTranslatedLyricLine();
      }
    }

    final cassetteWidget = CassetteWidget(
      skin: ctrl.currentSkin,
      title: item?.title ?? 'RETROTAPE',
      subtitle: ctrl.effectiveDisplaySubtitle,
      isSideB: ctrl.isSideB,
      isStream: isStream,
      progress: ctrl.progress,
      transportMode: ctrl.transportMode,
      isEjected: ctrl.isEjected,
      isDark: colors.isDark,
      onTapFlip: ctrl.flipSide,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Slim Top Control Bar (Image 1 style: Walkman, Theme, Volume Slider, SFX, Menu)
        _buildTopControlBar(
          ctrl: ctrl,
          colors: colors,
          isWide: isWide,
          hasLyrics: hasLyrics,
        ),

        SizedBox(height: fitHeight ? 8 : 10),

        // 2. Wide Stereo VU Meter Bay (Image 3 Analog Fan VU / Image 1 Studio LED VU)
        VuMeterWidget(
          isPlaying: ctrl.isPlaying,
          isBuffering: ctrl.isBuffering,
          volume: ctrl.volume,
          analogMode: ctrl.analogVu,
          colors: colors,
          liveAudioLevels: ctrl.liveAudioLevels,
          useRealAudioLevels: ctrl.isRealAudioVuActive,
          onToggleMode: ctrl.toggleVuMode,
        ),

        SizedBox(height: fitHeight ? 8 : 12),

        // 3. Large Recessed Cassette Bay (scales automatically on desktop so transport keys stay 100% visible)
        if (fitHeight)
          Expanded(
            child: Center(child: cassetteWidget),
          )
        else
          cassetteWidget,

        // Live synced lyric ribbon directly under the cassette
        if (liveLyricLine != null) ...[
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () => _openLyrics(isWide: isWide),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: colors.isDark
                    ? const Color(0xFF1A160E)
                    : const Color(0xFFE7F0FD),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: colors.accent.withValues(alpha: 0.48),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.lyrics_rounded, size: 15, color: colors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: Column(
                        key: ValueKey('$liveLyricLine|$liveTranslatedLine|${ctrl.translationMode.index}'),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            ctrl.translationMode ==
                                        LyricsTranslationMode.spanishOnly &&
                                    liveTranslatedLine != null
                                ? liveTranslatedLine
                                : liveLyricLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.isDark
                                  ? const Color(0xFFFFE599)
                                  : const Color(0xFF154B9C),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (ctrl.translationMode ==
                                  LyricsTranslationMode.bilingual &&
                              liveTranslatedLine != null &&
                              liveTranslatedLine.toLowerCase() !=
                                  liveLyricLine.trim().toLowerCase())
                            Text(
                              liveTranslatedLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.secondaryAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  GestureDetector(
                    onTap: ctrl.cycleTranslationMode,
                    child: Tooltip(
                      message: 'Traducir letra al español (Off / Bilingüe / Solo ES)',
                      child: Icon(
                        Icons.translate_rounded,
                        size: 15,
                        color: ctrl.translationMode != LyricsTranslationMode.off
                            ? colors.secondaryAccent
                            : colors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _openKaraokeMode,
                    child: Tooltip(
                      message: 'Abrir Modo Karaoke a pantalla completa',
                      child: Icon(
                        Icons.mic_external_on_rounded,
                        size: 16,
                        color: colors.accent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],

        SizedBox(height: fitHeight ? 8 : 12),

        // 4. Track Metadata Row (Mini cassette / cover art + Title/Artist + Favorite/Shuffle/Repeat)
        _buildTrackMetadataRow(
          ctrl: ctrl,
          colors: colors,
          isStream: isStream,
          isWide: isWide,
          hasLyrics: hasLyrics,
        ),

        SizedBox(height: fitHeight ? 6 : 8),

        // 5. Glowing Progress Timeline Slider + Timers (Image 1 & 3)
        _buildProgressBar(ctrl: ctrl, colors: colors, isStream: isStream),

        SizedBox(height: fitHeight ? 8 : 10),

        // 6. Sony CFS-1000 / ZILBA'P 3D Mechanical Piano-Key Transport Deck (Image 5)
        // Tap PREV/NEXT to switch tracks; hold PREV/NEXT for continuous mechanical REW/FF.
        TransportDeck(
          mode: ctrl.transportMode,
          isEjected: ctrl.isEjected,
          colors: colors,
          onPrevious: ctrl.previousTrack,
          onRewindHoldStart: () => ctrl.startContinuousScrub(forward: false),
          onRewindHoldEnd: ctrl.stopContinuousScrub,
          onStop: ctrl.stop,
          onPlay: ctrl.playOrResume,
          onNext: ctrl.nextTrack,
          onFastForwardHoldStart: () => ctrl.startContinuousScrub(forward: true),
          onFastForwardHoldEnd: ctrl.stopContinuousScrub,
          onPause: ctrl.pause,
          onEject: () async {
            await ctrl.triggerEject();
            if (!isWide && mounted) {
              _openMobileDrawer(initialTab: 0);
            }
          },
        ),

        if (ctrl.statusMessage != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: colors.accent.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: colors.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ctrl.statusMessage!,
                    style: TextStyle(color: colors.textPrimary, fontSize: 12),
                  ),
                ),
                GestureDetector(
                  onTap: ctrl.clearStatusMessage,
                  child: Icon(
                    Icons.close_rounded,
                    size: 16,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTopControlBar({
    required AudioController ctrl,
    required RetroThemeColors colors,
    required bool isWide,
    required bool hasLyrics,
  }) {
    return Row(
      children: [
        _CircularDeckBtn(
          icon: Icons.fullscreen_rounded,
          tooltip: 'Modo Walkman WM-EX610',
          colors: colors,
          onTap: _openWalkmanMode,
        ),
        const SizedBox(width: 6),
        _CircularDeckBtn(
          icon: ctrl.isDarkMode
              ? Icons.light_mode_rounded
              : Icons.dark_mode_rounded,
          tooltip: ctrl.isDarkMode ? 'Cambiar a modo claro' : 'Cambiar a modo oscuro',
          colors: colors,
          onTap: ctrl.toggleThemeMode,
        ),
        const SizedBox(width: 6),
        _CircularDeckBtn(
          icon: Icons.lyrics_rounded,
          tooltip: 'Letras sincronizadas',
          colors: colors,
          active: hasLyrics,
          onTap: () => _openLyrics(isWide: isWide),
        ),
        const SizedBox(width: 6),
        _CircularDeckBtn(
          icon: Icons.equalizer_rounded,
          tooltip: 'Ecualizador 10 bandas y temporizador',
          colors: colors,
          active: ctrl.equalizer.hasAnyActiveAudioEffect ||
              ctrl.isSleepTimerActive,
          onTap: _openEqualizerSheet,
        ),
        if (ctrl.supportsHomeScreenWidget &&
            !ctrl.ignoringBatteryOptimizations) ...[
          const SizedBox(width: 6),
          _CircularDeckBtn(
            icon: Icons.battery_alert_rounded,
            tooltip: 'Permitir reproducción en 2º plano sin restricciones de batería',
            colors: colors,
            active: true,
            onTap: ctrl.requestDisableBatteryOptimization,
          ),
        ],
        const SizedBox(width: 6),
        // Calibrated Volume Slider (Image 1 top bar)
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              activeTrackColor: colors.accent,
              inactiveTrackColor: colors.isDark
                  ? const Color(0xFF0E1117)
                  : const Color(0xFFC0C8D6),
              thumbColor: colors.accentGlow,
              overlayColor: colors.accent.withValues(alpha: 0.22),
            ),
            child: Slider(
              value: ctrl.volume,
              min: 0,
              max: 100,
              onChanged: ctrl.setVolume,
            ),
          ),
        ),
        _CircularDeckBtn(
          icon: ctrl.sfxEnabled
              ? Icons.volume_up_rounded
              : Icons.volume_off_rounded,
          tooltip: ctrl.sfxEnabled
              ? 'Sonidos mecánicos activados'
              : 'Sonidos mecánicos silenciados',
          colors: colors,
          active: ctrl.sfxEnabled,
          onTap: ctrl.toggleSfx,
        ),
        if (!isWide) ...[
          const SizedBox(width: 6),
          _CircularDeckBtn(
            icon: Icons.queue_music_rounded,
            tooltip: 'Biblioteca, Radios, Letras y Skins',
            colors: colors,
            onTap: () => _openMobileDrawer(initialTab: 0),
          ),
        ],
      ],
    );
  }

  Widget _buildTrackMetadataRow({
    required AudioController ctrl,
    required RetroThemeColors colors,
    required bool isStream,
    required bool isWide,
    required bool hasLyrics,
  }) {
    final item = ctrl.currentItem;
    final coverPath = item?.coverArtPath;
    final hasCoverFile =
        coverPath != null && coverPath.isNotEmpty && File(coverPath).existsSync();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Album artwork (when embedded cover exists) or miniature retro cassette sleeve badge
        GestureDetector(
          onTap: ctrl.flipSide,
          child: Tooltip(
            message: 'Toca para girar Lado A / Lado B',
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: colors.isDark
                    ? const Color(0xFF141820)
                    : const Color(0xFFDCE2EC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: ctrl.currentSkin.labelAccent.withValues(alpha: 0.75),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: colors.isDark ? 0.45 : 0.14),
                    blurRadius: 6,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: hasCoverFile
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8.5),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.file(
                            File(coverPath),
                            fit: BoxFit.cover,
                            cacheWidth: 168,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              color: Colors.black.withValues(alpha: 0.65),
                              child: Text(
                                '${ctrl.isSideB ? "B" : "A"} · ${_tapeCounter(ctrl.position)}',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.accent,
                                  fontFamily: 'monospace',
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 40,
                          height: 24,
                          decoration: BoxDecoration(
                            color: ctrl.currentSkin.shellPrimary,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: ctrl.currentSkin.labelAccent,
                              width: 1.2,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              ctrl.isSideB ? 'LADO B' : 'LADO A',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 7.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _tapeCounter(ctrl.position),
                          style: TextStyle(
                            color: colors.accent,
                            fontFamily: 'monospace',
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),

        const SizedBox(width: 12),

        // Track Title, Artist / Station, Album / Status
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item?.title ?? 'RETROTAPE',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.accent,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                ctrl.effectiveDisplaySubtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                ctrl.activeMixtape != null
                    ? 'MIXTAPE: ${ctrl.activeMixtape!.name} · ${ctrl.isSideB ? "LADO B" : "LADO A"}'
                    : (ctrl.activeFolderLabel != null
                        ? 'CARPETA: ${ctrl.activeFolderLabel} · ${ctrl.activeFolderTrackCount} pistas'
                        : (isStream
                            ? 'FM · ${item!.genre.toUpperCase()} · ${ctrl.currentSkin.name}'
                            : '${ctrl.currentSkin.name} · ${ctrl.localTracks.length} pistas${ctrl.upNextQueue.isNotEmpty ? " · Cola ${ctrl.upNextQueue.length}" : ""}')),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(width: 6),

        // Clean right action row: Favorite, Shuffle, Repeat (Prev/Next live on big Sony piano keys)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (item != null) ...[
              _MiniDeckIcon(
                icon: ctrl.isFavorite(item.id)
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                tooltip: ctrl.isFavorite(item.id)
                    ? 'Quitar de favoritos'
                    : 'Añadir a favoritos',
                colors: colors,
                active: ctrl.isFavorite(item.id),
                onTap: () => ctrl.toggleFavorite(item.id),
              ),
              const SizedBox(width: 5),
            ],
            _MiniDeckIcon(
              icon: Icons.shuffle_rounded,
              tooltip: 'Aleatorio',
              colors: colors,
              active: ctrl.shuffle,
              onTap: ctrl.toggleShuffle,
            ),
            const SizedBox(width: 5),
            _MiniDeckIcon(
              icon: Icons.repeat_one_rounded,
              tooltip: 'Repetir pista',
              colors: colors,
              active: ctrl.repeatOne,
              onTap: ctrl.toggleRepeatOne,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildProgressBar({
    required AudioController ctrl,
    required RetroThemeColors colors,
    required bool isStream,
  }) {
    final maxMs = ctrl.duration.inMilliseconds > 0
        ? ctrl.duration.inMilliseconds.toDouble()
        : 1.0;
    final posMs = ctrl.position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Column(
      children: [
        SizedBox(
          height: 28,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 5.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7.5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: colors.accent,
              inactiveTrackColor: colors.isDark
                  ? const Color(0xFF0E1117)
                  : const Color(0xFFC2CAD8),
              thumbColor: colors.accentGlow,
              overlayColor: colors.accent.withValues(alpha: 0.24),
            ),
            child: Slider(
              value: isStream ? 0.5 : posMs,
              min: 0.0,
              max: isStream ? 1.0 : maxMs,
              onChanged: isStream
                  ? null
                  : (v) => ctrl.seek(Duration(milliseconds: v.round())),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _formatDuration(ctrl.position),
                style: TextStyle(
                  color: colors.accent,
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (ctrl.isSleepTimerActive)
                GestureDetector(
                  onTap: _openEqualizerSheet,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.6),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.bedtime_rounded,
                          size: 11,
                          color: colors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          ctrl.sleepTimerRemaining != null
                              ? _formatDuration(ctrl.sleepTimerRemaining!)
                              : 'FIN PISTA',
                          style: TextStyle(
                            color: colors.accent,
                            fontFamily: 'monospace',
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Text(
                ctrl.isBuffering
                    ? 'CONECTANDO...'
                    : (isStream
                        ? 'EN VIVO · FM'
                        : _formatDuration(ctrl.duration)),
                style: TextStyle(
                  color: colors.textMuted,
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CircularDeckBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final RetroThemeColors colors;
  final bool active;
  final VoidCallback onTap;

  const _CircularDeckBtn({
    required this.icon,
    required this.tooltip,
    required this.colors,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors.isDark
                  ? const [Color(0xFF343B47), Color(0xFF191D25)]
                  : const [Color(0xFFFFFFFF), Color(0xFFD6DCE6)],
            ),
            border: Border.all(
              color: active ? colors.accent : colors.surfaceBorder,
              width: active ? 1.5 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: colors.isDark ? 0.45 : 0.12),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(
            icon,
            size: 17,
            color: active ? colors.accent : colors.iconColor,
          ),
        ),
      ),
    );
  }
}

class _MiniDeckIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final RetroThemeColors colors;
  final bool active;
  final VoidCallback onTap;

  const _MiniDeckIcon({
    required this.icon,
    required this.tooltip,
    required this.colors,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 26,
          decoration: BoxDecoration(
            color: active
                ? colors.accent.withValues(alpha: 0.16)
                : colors.surfaceCard,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: active ? colors.accent : colors.surfaceBorder,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color: active ? colors.accent : colors.iconColor,
          ),
        ),
      ),
    );
  }
}
