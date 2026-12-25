import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/audio_controller.dart';
import '../widgets/cassette_widget.dart';

class WalkmanScreen extends StatefulWidget {
  final AudioController controller;

  const WalkmanScreen({
    super.key,
    required this.controller,
  });

  @override
  State<WalkmanScreen> createState() => _WalkmanScreenState();
}

class _WalkmanScreenState extends State<WalkmanScreen> {
  bool _rotateToLandscape = true;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 359999);
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isNaturallyPortrait = screenSize.height > screenSize.width;
    final applyRotation = isNaturallyPortrait && _rotateToLandscape;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      body: SafeArea(
        child: RotatedBox(
          quarterTurns: applyRotation ? 1 : 0,
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final ctrl = widget.controller;
              final item = ctrl.currentItem;
              final isStream = item?.isStream ?? false;

              String? liveLyric;
              if (ctrl.currentLyrics != null && ctrl.currentLyrics!.hasSynced) {
                final idx = ctrl.currentLyrics!.activeIndexAt(
                  ctrl.position,
                  offset: Duration(milliseconds: ctrl.lyricsOffsetMs),
                );
                if (idx >= 0 && idx < ctrl.currentLyrics!.syncedLines.length) {
                  liveLyric = ctrl.currentLyrics!.syncedLines[idx].text;
                }
              }

              return Container(
                margin: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  // Classic 1980s Sony Walkman metallic cobalt/gunmetal body
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF1F2B40),
                      Color(0xFF151C2B),
                      Color(0xFF101520),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFF5D6D85),
                    width: 2.2,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black87,
                      blurRadius: 24,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Walkman brushed aluminum top nameplate bezel
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFF394352),
                            Color(0xFF28303D),
                            Color(0xFF353E4D),
                          ],
                        ),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(21),
                        ),
                        border: Border(
                          bottom: BorderSide(
                            color: Color(0xFF6B7B94),
                            width: 1.2,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          // Red BATT LED indicator
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: ctrl.isPlaying
                                  ? const Color(0xFFFF3B30)
                                  : const Color(0xFF6B2420),
                              boxShadow: ctrl.isPlaying
                                  ? [
                                      BoxShadow(
                                        color: const Color(0xFFFF3B30)
                                            .withValues(alpha: 0.85),
                                        blurRadius: 8,
                                      ),
                                    ]
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            'BATT',
                            style: TextStyle(
                              color: Color(0xFFB4C0D4),
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(width: 14),
                          const Text(
                            'WALKMAN',
                            style: TextStyle(
                              color: Color(0xFFF2F5FA),
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 3.0,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE86A1A),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'AUTO REVERSE',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            isStream
                                ? 'FM · ${_formatDuration(ctrl.position)}'
                                : '${_formatDuration(ctrl.position)} / ${_formatDuration(ctrl.duration)}',
                            style: const TextStyle(
                              color: Color(0xFF8CFFBE),
                              fontFamily: 'monospace',
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(width: 10),
                          _WalkmanTopBtn(
                            icon: Icons.album_rounded,
                            tooltip: 'Cambiar diseño de cassette',
                            onTap: ctrl.cycleNextSkin,
                          ),
                          if (isNaturallyPortrait) ...[
                            const SizedBox(width: 6),
                            _WalkmanTopBtn(
                              icon: Icons.screen_rotation_rounded,
                              tooltip: 'Rotar vista Walkman',
                              onTap: () => setState(
                                () => _rotateToLandscape = !_rotateToLandscape,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          _WalkmanTopBtn(
                            icon: Icons.close_fullscreen_rounded,
                            tooltip: 'Salir del modo Walkman',
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),

                    // Giant Fullscreen Walkman Acrylic Cassette Door
                    Expanded(
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _showControls = !_showControls),
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0A0C10),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xFF475469),
                              width: 2.0,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black87,
                                blurRadius: 16,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Full-bleed cassette filling the Walkman door
                              Center(
                                child: FittedBox(
                                  fit: BoxFit.contain,
                                  child: SizedBox(
                                    width: 680,
                                    child: CassetteWidget(
                                      skin: ctrl.currentSkin,
                                      title: item?.title ?? 'WALKMAN MIX',
                                      subtitle: item?.subtitle ??
                                          ctrl.currentSkin.name,
                                      isSideB: ctrl.isSideB,
                                      isStream: isStream,
                                      progress: ctrl.progress,
                                      transportMode: ctrl.transportMode,
                                      isEjected: false,
                                      onTapFlip: ctrl.flipSide,
                                    ),
                                  ),
                                ),
                              ),

                              // Subtle Walkman door acrylic sheen lines
                              Positioned(
                                top: 6,
                                left: 10,
                                child: Text(
                                  ctrl.currentSkin.name.toUpperCase(),
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.35),
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.5,
                                  ),
                                ),
                              ),

                              // Floating synced lyric subtitle at bottom of door
                              if (liveLyric != null)
                                Positioned(
                                  left: 14,
                                  right: 14,
                                  bottom: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.72),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: const Color(0xFFF5B942)
                                            .withValues(alpha: 0.55),
                                      ),
                                    ),
                                    child: Text(
                                      liveLyric,
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFFFFE599),
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Tactile metallic Walkman edge transport bar
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 220),
                      crossFadeState: _showControls
                          ? CrossFadeState.showFirst
                          : CrossFadeState.showSecond,
                      secondChild: const SizedBox(height: 6),
                      firstChild: Container(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _WalkmanKey(
                              icon: Icons.skip_previous_rounded,
                              label: 'PREV',
                              onTap: ctrl.previousTrack,
                            ),
                            const SizedBox(width: 8),
                            _WalkmanKey(
                              icon: Icons.fast_rewind_rounded,
                              label: 'REW',
                              active:
                                  ctrl.transportMode == TapeTransportMode.rewind,
                              onTap: ctrl.rewindBurst,
                            ),
                            const SizedBox(width: 8),
                            _WalkmanKey(
                              icon: ctrl.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              label: ctrl.isPlaying ? 'PAUSE' : 'PLAY',
                              active: ctrl.isPlaying,
                              accentColor: const Color(0xFF28D17C),
                              isPrimary: true,
                              onTap: ctrl.togglePlayPause,
                            ),
                            const SizedBox(width: 8),
                            _WalkmanKey(
                              icon: Icons.stop_rounded,
                              label: 'STOP',
                              onTap: ctrl.stop,
                            ),
                            const SizedBox(width: 8),
                            _WalkmanKey(
                              icon: Icons.fast_forward_rounded,
                              label: 'FF',
                              active: ctrl.transportMode ==
                                  TapeTransportMode.fastForward,
                              onTap: ctrl.fastForwardBurst,
                            ),
                            const SizedBox(width: 8),
                            _WalkmanKey(
                              icon: Icons.skip_next_rounded,
                              label: 'NEXT',
                              onTap: ctrl.nextTrack,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WalkmanTopBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _WalkmanTopBtn({
    required this.icon,
    required this.tooltip,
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
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF1A202B),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF566378)),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFFE6ECF5)),
        ),
      ),
    );
  }
}

class _WalkmanKey extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool isPrimary;
  final Color accentColor;
  final VoidCallback onTap;

  const _WalkmanKey({
    required this.icon,
    required this.label,
    this.active = false,
    this.isPrimary = false,
    this.accentColor = const Color(0xFFF5B942),
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        HapticFeedback.mediumImpact();
        onTap();
      },
      child: Container(
        width: isPrimary ? 68 : 50,
        height: 44,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: active
                ? const [Color(0xFF212836), Color(0xFF151A24)]
                : const [Color(0xFF475264), Color(0xFF28303E)],
          ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? accentColor : const Color(0xFF6B7B94),
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: isPrimary ? 22 : 18,
              color: active ? accentColor : const Color(0xFFF2F5FA),
            ),
            Text(
              label,
              style: TextStyle(
                color: active ? accentColor : const Color(0xFFB4C0D4),
                fontSize: 7.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.7,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
