import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../models/cassette_skin.dart';
import '../services/audio_controller.dart';
import 'cassette_painter.dart';

class CassetteWidget extends StatefulWidget {
  final CassetteSkin skin;
  final String title;
  final String subtitle;
  final bool isSideB;
  final bool isStream;
  final double progress;
  final TapeTransportMode transportMode;
  final bool isEjected;
  final bool isDark;
  final VoidCallback? onTapFlip;

  const CassetteWidget({
    super.key,
    required this.skin,
    required this.title,
    required this.subtitle,
    required this.isSideB,
    required this.isStream,
    required this.progress,
    required this.transportMode,
    required this.isEjected,
    this.isDark = true,
    this.onTapFlip,
  });

  @override
  State<CassetteWidget> createState() => _CassetteWidgetState();
}

class _CassetteWidgetState extends State<CassetteWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _leftAngle = 0.0;
  double _rightAngle = 0.0;
  double _currentLinearSpeed = 0.0;
  double _streamPhase = 0.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0)
            .clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    final targetSpeed = switch (widget.transportMode) {
      TapeTransportMode.playing => 1.0,
      TapeTransportMode.fastForward => 5.5,
      TapeTransportMode.rewind => -5.5,
      TapeTransportMode.paused => 0.0,
      TapeTransportMode.stopped => 0.0,
    };

    // Smooth mechanical inertia for motor spin-up / spin-down
    _currentLinearSpeed +=
        (targetSpeed - _currentLinearSpeed) * min(1.0, dt * 10.0);

    if (_currentLinearSpeed.abs() < 0.002 && targetSpeed == 0.0) {
      _currentLinearSpeed = 0.0;
      return;
    }

    if (widget.isStream && _currentLinearSpeed.abs() > 0.05) {
      _streamPhase += dt * 0.04 * _currentLinearSpeed.sign;
    }

    final effectiveProgress = _effectiveProgress();

    // Conserved area radii (normalized 1.0 to 2.2) so angular velocity matches real tape physics:
    // smaller spool spins faster, larger spool spins slower.
    const minR = 1.0;
    const maxR = 2.15;
    final leftR = sqrt(minR * minR + (1.0 - effectiveProgress) * (maxR * maxR - minR * minR));
    final rightR = sqrt(minR * minR + effectiveProgress * (maxR * maxR - minR * minR));

    const baseRadPerSec = 3.2;
    setState(() {
      _leftAngle = (_leftAngle + (baseRadPerSec * _currentLinearSpeed / leftR) * dt) % (pi * 2);
      _rightAngle = (_rightAngle + (baseRadPerSec * _currentLinearSpeed / rightR) * dt) % (pi * 2);
    });
  }

  double _effectiveProgress() {
    if (!widget.isStream) return widget.progress.clamp(0.0, 1.0);
    return 0.5 + 0.28 * sin(_streamPhase);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = widget.transportMode == TapeTransportMode.playing ||
        widget.transportMode == TapeTransportMode.fastForward ||
        widget.transportMode == TapeTransportMode.rewind;

    return GestureDetector(
      onDoubleTap: widget.onTapFlip,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutBack,
        offset: widget.isEjected ? const Offset(0, -0.10) : Offset.zero,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutBack,
          scale: widget.isEjected ? 0.94 : 1.0,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: widget.isDark
                  ? const Color(0xFF0C0E12)
                  : const Color(0xFFD2D7E0),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: widget.isDark
                    ? const Color(0xFF39404E)
                    : const Color(0xFFB5BECC),
                width: 1.6,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: widget.isDark ? 0.55 : 0.18),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: AspectRatio(
              aspectRatio: 1.58,
              child: CustomPaint(
                painter: CassettePainter(
                  skin: widget.skin,
                  title: widget.title,
                  subtitle: widget.subtitle,
                  isSideB: widget.isSideB,
                  isStream: widget.isStream,
                  progress: _effectiveProgress(),
                  leftReelAngle: _leftAngle,
                  rightReelAngle: _rightAngle,
                  isPlaying: isPlaying,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
