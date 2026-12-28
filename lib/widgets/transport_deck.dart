import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/audio_controller.dart';
import '../theme/retro_theme.dart';

/// Mechanical 6-key piano-key cassette transport deck inspired by the classic
/// Sony CFS-1000 / ZILBA'P boombox: brushed silkscreened legend strip above
/// a deep recessed black key-well housing 6 chunky 3D metallic piano keys that
/// physically depress and latch down.
class TransportDeck extends StatelessWidget {
  final TapeTransportMode mode;
  final bool isEjected;
  final RetroThemeColors colors;
  final VoidCallback onRewind;
  final VoidCallback? onRewindHoldStart;
  final VoidCallback? onRewindHoldEnd;
  final VoidCallback onStop;
  final VoidCallback onPlay;
  final VoidCallback onFastForward;
  final VoidCallback? onFastForwardHoldStart;
  final VoidCallback? onFastForwardHoldEnd;
  final VoidCallback onPause;
  final VoidCallback onEject;

  const TransportDeck({
    super.key,
    required this.mode,
    required this.isEjected,
    required this.colors,
    required this.onRewind,
    this.onRewindHoldStart,
    this.onRewindHoldEnd,
    required this.onStop,
    required this.onPlay,
    required this.onFastForward,
    this.onFastForwardHoldStart,
    this.onFastForwardHoldEnd,
    required this.onPause,
    required this.onEject,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0A0C10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colors.isDark
              ? const Color(0xFF424956)
              : const Color(0xFF9EA7B5),
          width: 1.6,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 12,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sony CFS-1000 satin aluminum silkscreened legend bar above the keys
            Container(
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colors.legendStripBg,
                    Color.lerp(colors.legendStripBg, Colors.black, 0.10)!,
                  ],
                ),
                border: const Border(
                  bottom: BorderSide(color: Color(0xFF1A1D22), width: 1.5),
                ),
              ),
              child: Row(
                children: [
                  _LegendCell(
                    symbol: '◀◀',
                    label: 'REW',
                    textColor: colors.legendStripText,
                  ),
                  _LegendCell(
                    symbol: '■',
                    label: 'STOP',
                    textColor: colors.legendStripText,
                  ),
                  _LegendCell(
                    symbol: '▶',
                    label: 'PLAY',
                    textColor: colors.legendStripText,
                    highlight: mode == TapeTransportMode.playing,
                    accentColor: colors.accent,
                  ),
                  _LegendCell(
                    symbol: '▶▶',
                    label: 'FF',
                    textColor: colors.legendStripText,
                  ),
                  _LegendCell(
                    symbol: '❚❚',
                    label: 'PAUSE',
                    textColor: colors.legendStripText,
                  ),
                  const _LegendCell(
                    symbol: '⏏',
                    label: 'CINTAS',
                    textColor: Colors.white,
                    isSonyRedBadge: true,
                  ),
                ],
              ),
            ),

            // Deep black recessed piano-key bay holding 6 chunky 3D silver keys
            Container(
              padding: const EdgeInsets.fromLTRB(6, 5, 6, 8),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF06070A),
                    Color(0xFF11141A),
                    Color(0xFF0A0C10),
                  ],
                ),
              ),
              child: Row(
                children: [
                  _SonyPianoKey(
                    icon: Icons.fast_rewind_rounded,
                    latched: mode == TapeTransportMode.rewind,
                    accentColor: colors.accent,
                    onPressed: onRewind,
                    onHoldStart: onRewindHoldStart,
                    onHoldEnd: onRewindHoldEnd,
                  ),
                  const SizedBox(width: 4),
                  _SonyPianoKey(
                    icon: Icons.stop_rounded,
                    latched: false,
                    accentColor: colors.accent,
                    onPressed: onStop,
                  ),
                  const SizedBox(width: 4),
                  _SonyPianoKey(
                    icon: Icons.play_arrow_rounded,
                    latched: mode == TapeTransportMode.playing,
                    accentColor: colors.accent,
                    isPlayKey: true,
                    onPressed: onPlay,
                  ),
                  const SizedBox(width: 4),
                  _SonyPianoKey(
                    icon: Icons.fast_forward_rounded,
                    latched: mode == TapeTransportMode.fastForward,
                    accentColor: colors.accent,
                    onPressed: onFastForward,
                    onHoldStart: onFastForwardHoldStart,
                    onHoldEnd: onFastForwardHoldEnd,
                  ),
                  const SizedBox(width: 4),
                  _SonyPianoKey(
                    icon: Icons.pause_rounded,
                    latched: mode == TapeTransportMode.paused,
                    accentColor: colors.accent,
                    onPressed: onPause,
                  ),
                  const SizedBox(width: 4),
                  _SonyPianoKey(
                    icon: Icons.eject_rounded,
                    latched: isEjected,
                    accentColor: const Color(0xFFD94432),
                    isEjectKey: true,
                    onPressed: onEject,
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

class _LegendCell extends StatelessWidget {
  final String symbol;
  final String label;
  final Color textColor;
  final bool isSonyRedBadge;
  final bool highlight;
  final Color accentColor;

  const _LegendCell({
    required this.symbol,
    required this.label,
    required this.textColor,
    this.isSonyRedBadge = false,
    this.highlight = false,
    this.accentColor = const Color(0xFFFF9B1A),
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Center(
        child: isSonyRedBadge
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFD64430),
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 7.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                  ),
                ),
              )
            : Text(
                '$symbol $label',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: highlight ? accentColor : textColor,
                  fontSize: 7.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                ),
              ),
      ),
    );
  }
}

class _SonyPianoKey extends StatefulWidget {
  final IconData icon;
  final bool latched;
  final Color accentColor;
  final bool isPlayKey;
  final bool isEjectKey;
  final VoidCallback onPressed;
  final VoidCallback? onHoldStart;
  final VoidCallback? onHoldEnd;

  const _SonyPianoKey({
    required this.icon,
    required this.latched,
    required this.accentColor,
    this.isPlayKey = false,
    this.isEjectKey = false,
    required this.onPressed,
    this.onHoldStart,
    this.onHoldEnd,
  });

  @override
  State<_SonyPianoKey> createState() => _SonyPianoKeyState();
}

class _SonyPianoKeyState extends State<_SonyPianoKey> {
  bool _fingerDown = false;
  bool _holding = false;

  @override
  Widget build(BuildContext context) {
    final depressed = _fingerDown || _holding || widget.latched;

    return Expanded(
      child: GestureDetector(
        onTapDown: (_) => setState(() => _fingerDown = true),
        onTapUp: (_) {
          setState(() => _fingerDown = false);
          if (!_holding) {
            HapticFeedback.mediumImpact();
            widget.onPressed();
          }
        },
        onTapCancel: () => setState(() => _fingerDown = false),
        onLongPressStart: widget.onHoldStart == null
            ? null
            : (_) {
                HapticFeedback.heavyImpact();
                setState(() {
                  _holding = true;
                  _fingerDown = true;
                });
                widget.onHoldStart?.call();
              },
        onLongPressEnd: widget.onHoldEnd == null
            ? null
            : (_) {
                setState(() {
                  _holding = false;
                  _fingerDown = false;
                });
                widget.onHoldEnd?.call();
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          height: 58,
          transform: Matrix4.translationValues(0, depressed ? 4.5 : 0.0, 0),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(3),
              bottom: Radius.circular(5),
            ),
            boxShadow: depressed
                ? const []
                : const [
                    BoxShadow(
                      color: Colors.black87,
                      offset: Offset(0, 4),
                      blurRadius: 4,
                    ),
                  ],
          ),
          child: Column(
            children: [
              // Active recessed status sliver at top of key well
              Container(
                height: 3.5,
                decoration: BoxDecoration(
                  color: widget.latched
                      ? widget.accentColor
                      : const Color(0xFF1F232B),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
                  boxShadow: widget.latched
                      ? [
                          BoxShadow(
                            color: widget.accentColor.withValues(alpha: 0.8),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
              ),

              // Sloped brushed-aluminum upper piano key body
              Expanded(
                flex: 72,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: depressed
                          ? const [
                              Color(0xFF818892),
                              Color(0xFFA0A7B0),
                              Color(0xFFB5BCC4),
                            ]
                          : const [
                              Color(0xFFB4BAC2),
                              Color(0xFFDCDFE3),
                              Color(0xFFF0F2F4),
                            ],
                    ),
                    border: Border(
                      left: BorderSide(
                        color: Colors.white.withValues(alpha: 0.45),
                        width: 0.8,
                      ),
                      right: BorderSide(
                        color: Colors.black.withValues(alpha: 0.35),
                        width: 0.9,
                      ),
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      widget.icon,
                      size: widget.isPlayKey ? 24 : 19,
                      color: widget.latched
                          ? (widget.isEjectKey
                              ? const Color(0xFFB8291B)
                              : const Color(0xFF11151C))
                          : const Color(0xFF232831),
                    ),
                  ),
                ),
              ),

              // Stepped bright specular bevel crease
              Container(
                height: 1.8,
                color: Colors.white.withValues(alpha: depressed ? 0.35 : 0.85),
              ),

              // Chunky lower dark-brushed front lip (classic Sony CFS-1000 profile!)
              Expanded(
                flex: 28,
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: depressed
                          ? const [Color(0xFF3E444D), Color(0xFF262A30)]
                          : const [Color(0xFF7B828D), Color(0xFF4B515B)],
                    ),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(4),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
