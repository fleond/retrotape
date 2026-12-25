import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/audio_controller.dart';

class TransportDeck extends StatelessWidget {
  final TapeTransportMode mode;
  final bool isEjected;
  final VoidCallback onRewind;
  final VoidCallback onPlay;
  final VoidCallback onPause;
  final VoidCallback onStop;
  final VoidCallback onFastForward;
  final VoidCallback onEject;

  const TransportDeck({
    super.key,
    required this.mode,
    required this.isEjected,
    required this.onRewind,
    required this.onPlay,
    required this.onPause,
    required this.onStop,
    required this.onFastForward,
    required this.onEject,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFF0C0D10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2A2E38), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          _MechanicalKey(
            label: 'REW',
            icon: Icons.fast_rewind_rounded,
            active: mode == TapeTransportMode.rewind,
            ledColor: const Color(0xFF00E5FF),
            onPressed: onRewind,
          ),
          const SizedBox(width: 6),
          _MechanicalKey(
            label: 'PLAY',
            icon: Icons.play_arrow_rounded,
            active: mode == TapeTransportMode.playing,
            ledColor: const Color(0xFF28D17C),
            isPrimary: true,
            onPressed: onPlay,
          ),
          const SizedBox(width: 6),
          _MechanicalKey(
            label: 'PAUSE',
            icon: Icons.pause_rounded,
            active: mode == TapeTransportMode.paused,
            ledColor: const Color(0xFFF5B942),
            onPressed: onPause,
          ),
          const SizedBox(width: 6),
          _MechanicalKey(
            label: 'STOP',
            icon: Icons.stop_rounded,
            active: mode == TapeTransportMode.stopped,
            ledColor: const Color(0xFF9EA6B8),
            onPressed: onStop,
          ),
          const SizedBox(width: 6),
          _MechanicalKey(
            label: 'FF',
            icon: Icons.fast_forward_rounded,
            active: mode == TapeTransportMode.fastForward,
            ledColor: const Color(0xFF00E5FF),
            onPressed: onFastForward,
          ),
          const SizedBox(width: 6),
          _MechanicalKey(
            label: 'EJECT',
            icon: Icons.eject_rounded,
            active: isEjected,
            ledColor: const Color(0xFFFF4D5A),
            onPressed: onEject,
          ),
        ],
      ),
    );
  }
}

class _MechanicalKey extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool active;
  final Color ledColor;
  final bool isPrimary;
  final VoidCallback onPressed;

  const _MechanicalKey({
    required this.label,
    required this.icon,
    required this.active,
    required this.ledColor,
    this.isPrimary = false,
    required this.onPressed,
  });

  @override
  State<_MechanicalKey> createState() => _MechanicalKeyState();
}

class _MechanicalKeyState extends State<_MechanicalKey> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final pressed = _down || widget.active;

    return Expanded(
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) {
          setState(() => _down = false);
          HapticFeedback.mediumImpact();
          widget.onPressed();
        },
        onTapCancel: () => setState(() => _down = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 95),
          height: 62,
          transform: Matrix4.translationValues(0, pressed ? 2.5 : 0.0, 0),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: pressed
                  ? const [Color(0xFF20232B), Color(0xFF17191F)]
                  : widget.isPrimary
                      ? const [Color(0xFF393E4A), Color(0xFF242830)]
                      : const [Color(0xFF323640), Color(0xFF1F222A)],
            ),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: widget.active
                  ? widget.ledColor.withValues(alpha: 0.75)
                  : const Color(0xFF474D5C),
              width: 1.2,
            ),
            boxShadow: pressed
                ? const []
                : const [
                    BoxShadow(
                      color: Colors.black87,
                      offset: Offset(0, 3),
                      blurRadius: 4,
                    ),
                  ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Tiny status LED
              Container(
                width: 14,
                height: 3.5,
                decoration: BoxDecoration(
                  color: widget.active
                      ? widget.ledColor
                      : const Color(0xFF13151A),
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: widget.active
                      ? [
                          BoxShadow(
                            color: widget.ledColor.withValues(alpha: 0.8),
                            blurRadius: 6,
                          ),
                        ]
                      : null,
                ),
              ),
              const SizedBox(height: 6),
              Icon(
                widget.icon,
                size: 21,
                color: widget.active
                    ? widget.ledColor
                    : const Color(0xFFE6EAF2),
              ),
              const SizedBox(height: 2),
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.active
                      ? widget.ledColor
                      : const Color(0xFF9EA6B8),
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
