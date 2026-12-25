import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/audio_controller.dart';
import '../widgets/cassette_widget.dart';
import '../widgets/library_panel.dart';
import '../widgets/transport_deck.dart';
import '../widgets/vu_meter_widget.dart';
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
      setState(() => _desktopPanelTab = 2);
    } else {
      _openMobileDrawer(initialTab: 2);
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
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: const Color(0xFF0D0F13),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 860;
              return ListenableBuilder(
                listenable: widget.controller,
                builder: (context, _) {
                  if (isWide) {
                    return Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 11,
                            child: SingleChildScrollView(
                              child: _buildHiFiDeck(isWide: true),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            flex: 9,
                            child: LibraryPanel(
                              controller: widget.controller,
                              initialTabIndex: _desktopPanelTab,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 20),
                    child: Column(
                      children: [
                        _buildHiFiDeck(isWide: false),
                        const SizedBox(height: 12),
                        _buildMobileQuickBar(),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHiFiDeck({required bool isWide}) {
    final ctrl = widget.controller;
    final item = ctrl.currentItem;
    final isStream = item?.isStream ?? false;
    final hasLyrics = ctrl.currentLyrics != null && !ctrl.currentLyrics!.isEmpty;

    String? liveLyricLine;
    if (ctrl.currentLyrics != null && ctrl.currentLyrics!.hasSynced) {
      final idx = ctrl.currentLyrics!.activeIndexAt(
        ctrl.position,
        offset: Duration(milliseconds: ctrl.lyricsOffsetMs),
      );
      if (idx >= 0 && idx < ctrl.currentLyrics!.syncedLines.length) {
        liveLyricLine = ctrl.currentLyrics!.syncedLines[idx].text;
      }
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F232C), Color(0xFF14171D)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF323745), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top faceplate header
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ctrl.isPlaying
                      ? const Color(0xFF28D17C)
                      : const Color(0xFFF5B942),
                  boxShadow: [
                    BoxShadow(
                      color: (ctrl.isPlaying
                              ? const Color(0xFF28D17C)
                              : const Color(0xFFF5B942))
                          .withValues(alpha: 0.7),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RETROTAPE',
                      style: TextStyle(
                        color: Color(0xFFF5F7FB),
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2.4,
                      ),
                    ),
                    Text(
                      'STEREO DECK · RT-84',
                      style: TextStyle(
                        color: Color(0xFF8C94A6),
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              _FaceplatePillButton(
                icon: Icons.flip_rounded,
                label: ctrl.isSideB ? 'LADO B' : 'LADO A',
                active: ctrl.isSideB,
                onTap: ctrl.flipSide,
              ),
              const SizedBox(width: 5),
              _FaceplatePillButton(
                icon: ctrl.sfxEnabled
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                label: 'SFX',
                active: ctrl.sfxEnabled,
                onTap: ctrl.toggleSfx,
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Quick mode strip: Walkman fullscreen + Synced Lyrics
          Row(
            children: [
              Expanded(
                child: _FaceplatePillButton(
                  icon: Icons.fullscreen_rounded,
                  label: 'WALKMAN',
                  active: false,
                  expand: true,
                  onTap: _openWalkmanMode,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _FaceplatePillButton(
                  icon: Icons.lyrics_rounded,
                  label: hasLyrics ? 'LETRAS · OK' : 'LETRAS',
                  active: hasLyrics,
                  expand: true,
                  onTap: () => _openLyrics(isWide: isWide),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Phosphor LCD Display
          _buildLcdScreen(ctrl),

          const SizedBox(height: 14),

          // Main animated cassette bay
          CassetteWidget(
            skin: ctrl.currentSkin,
            title: item?.title ?? 'RETROTAPE MIX',
            subtitle: item?.subtitle ?? 'Elige una carpeta o emisora',
            isSideB: ctrl.isSideB,
            isStream: isStream,
            progress: ctrl.progress,
            transportMode: ctrl.transportMode,
            isEjected: ctrl.isEjected,
            onTapFlip: ctrl.flipSide,
          ),

          // Live synced lyric ticker right below cassette when active
          if (liveLyricLine != null) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => _openLyrics(isWide: isWide),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF19160E),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFF5B942).withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.lyrics_rounded,
                      size: 15,
                      color: Color(0xFFF5B942),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Text(
                          liveLyricLine,
                          key: ValueKey(liveLyricLine),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFFFE599),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 12),

          // Stereo VU Meter
          VuMeterWidget(
            isPlaying: ctrl.isPlaying,
            isBuffering: ctrl.isBuffering,
            volume: ctrl.volume,
            analogMode: ctrl.analogVu,
            onToggleMode: ctrl.toggleVuMode,
          ),

          const SizedBox(height: 12),

          // Scrub bar + Volume + Track Skip / Shuffle / Repeat
          _buildControlsStrip(ctrl, isStream),

          const SizedBox(height: 12),

          // Mechanical Transport Keys
          TransportDeck(
            mode: ctrl.transportMode,
            isEjected: ctrl.isEjected,
            onRewind: ctrl.rewindBurst,
            onPlay: ctrl.playOrResume,
            onPause: ctrl.pause,
            onStop: ctrl.stop,
            onFastForward: ctrl.fastForwardBurst,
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
                color: const Color(0xFF101319),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFFF5B942).withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: Color(0xFFF5B942),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ctrl.statusMessage!,
                      style: const TextStyle(
                        color: Color(0xFFDCE2EE),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: ctrl.clearStatusMessage,
                    child: const Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: Color(0xFF8C94A6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLcdScreen(AudioController ctrl) {
    final item = ctrl.currentItem;
    final isStream = item?.isStream ?? false;
    final statusLabel = ctrl.isBuffering
        ? 'BUFFERING'
        : switch (ctrl.transportMode) {
            TapeTransportMode.playing => isStream ? 'ON AIR' : 'PLAY',
            TapeTransportMode.paused => 'PAUSE',
            TapeTransportMode.fastForward => 'FF >>',
            TapeTransportMode.rewind => '<< REW',
            TapeTransportMode.stopped => 'STOP',
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0A110E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF22362C), width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFF28D17C).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: const Color(0xFF28D17C).withValues(alpha: 0.55),
                        ),
                      ),
                      child: Text(
                        statusLabel,
                        style: const TextStyle(
                          color: Color(0xFF42F59B),
                          fontFamily: 'monospace',
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      isStream
                          ? 'FM · ${item!.genre.toUpperCase()}'
                          : ctrl.currentSkin.typeBadge,
                      style: const TextStyle(
                        color: Color(0xFF66B88D),
                        fontFamily: 'monospace',
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  item?.title ?? 'LISTO PARA REPRODUCIR',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF8CFFBE),
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFF060807),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: const Color(0xFF2C3E35)),
                ),
                child: Text(
                  _tapeCounter(ctrl.position),
                  style: const TextStyle(
                    color: Color(0xFFF5D06B),
                    fontFamily: 'monospace',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.2,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isStream
                    ? 'LIVE · ${_formatDuration(ctrl.position)}'
                    : '${_formatDuration(ctrl.position)} / ${_formatDuration(ctrl.duration)}',
                style: const TextStyle(
                  color: Color(0xFF66B88D),
                  fontFamily: 'monospace',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildControlsStrip(AudioController ctrl, bool isStream) {
    final maxMs = ctrl.duration.inMilliseconds > 0
        ? ctrl.duration.inMilliseconds.toDouble()
        : 1.0;
    final posMs =
        ctrl.position.inMilliseconds.toDouble().clamp(0.0, maxMs);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFF101217),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF272C36)),
      ),
      child: Column(
        children: [
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
              activeTrackColor: const Color(0xFFF5B942),
              inactiveTrackColor: const Color(0xFF2B303C),
              thumbColor: const Color(0xFFFFD166),
              overlayColor: const Color(0x33F5B942),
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
          Row(
            children: [
              IconButton(
                tooltip: 'Anterior',
                onPressed: ctrl.previousTrack,
                icon: const Icon(
                  Icons.skip_previous_rounded,
                  color: Color(0xFFDCE2EE),
                ),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Siguiente',
                onPressed: ctrl.nextTrack,
                icon: const Icon(
                  Icons.skip_next_rounded,
                  color: Color(0xFFDCE2EE),
                ),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Aleatorio',
                onPressed: ctrl.toggleShuffle,
                icon: Icon(
                  Icons.shuffle_rounded,
                  size: 19,
                  color: ctrl.shuffle
                      ? const Color(0xFFF5B942)
                      : const Color(0xFF6B7385),
                ),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Repetir pista',
                onPressed: ctrl.toggleRepeatOne,
                icon: Icon(
                  Icons.repeat_one_rounded,
                  size: 19,
                  color: ctrl.repeatOne
                      ? const Color(0xFFF5B942)
                      : const Color(0xFF6B7385),
                ),
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 6),
              const Icon(
                Icons.volume_down_rounded,
                size: 18,
                color: Color(0xFF8C94A6),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                    activeTrackColor: const Color(0xFF28D17C),
                    inactiveTrackColor: const Color(0xFF2B303C),
                    thumbColor: const Color(0xFF5CF2A6),
                  ),
                  child: Slider(
                    value: ctrl.volume,
                    min: 0,
                    max: 100,
                    onChanged: ctrl.setVolume,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileQuickBar() {
    final ctrl = widget.controller;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1F242E),
              foregroundColor: const Color(0xFFF5B942),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFF343B4B)),
              ),
            ),
            onPressed: () => _openMobileDrawer(initialTab: 0),
            icon: const Icon(Icons.folder_copy_rounded, size: 17),
            label: Text(
              'Biblioteca (${ctrl.localTracks.length}) · Radios (${ctrl.radioStations.length})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1F242E),
              foregroundColor: const Color(0xFF42F59B),
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFF2B4237)),
              ),
            ),
            onPressed: () => _openMobileDrawer(initialTab: 2),
            icon: const Icon(Icons.lyrics_rounded, size: 17),
            label: const Text(
              'Letras Sync',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FaceplatePillButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool expand;
  final VoidCallback onTap;

  const _FaceplatePillButton({
    required this.icon,
    required this.label,
    required this.active,
    this.expand = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF2B2415) : const Color(0xFF12151B),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? const Color(0xFFF5B942).withValues(alpha: 0.75)
                : const Color(0xFF2E3442),
          ),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 13.5,
              color:
                  active ? const Color(0xFFF5B942) : const Color(0xFF8C94A6),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: active
                    ? const Color(0xFFF5B942)
                    : const Color(0xFF9EA6B8),
                fontSize: 9.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
