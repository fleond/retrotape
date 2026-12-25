import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

class VuMeterWidget extends StatefulWidget {
  final bool isPlaying;
  final bool isBuffering;
  final double volume; // 0..100
  final bool analogMode;
  final VoidCallback onToggleMode;

  const VuMeterWidget({
    super.key,
    required this.isPlaying,
    required this.isBuffering,
    required this.volume,
    required this.analogMode,
    required this.onToggleMode,
  });

  @override
  State<VuMeterWidget> createState() => _VuMeterWidgetState();
}

class _VuMeterWidgetState extends State<VuMeterWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final Random _rng = Random();
  double _time = 0.0;
  double _leftLevel = 0.0;
  double _rightLevel = 0.0;
  double _leftPeak = 0.0;
  double _rightPeak = 0.0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    _time = elapsed.inMilliseconds / 1000.0;
    final volFactor = (widget.volume / 100.0).clamp(0.0, 1.0);

    double targetL = 0.0;
    double targetR = 0.0;

    if (widget.isPlaying && !widget.isBuffering && volFactor > 0.01) {
      // Rich organic multi-harmonic stereo envelope mimicking music dynamics
      final beat = 0.5 + 0.5 * sin(_time * 6.8);
      final groove = 0.5 + 0.5 * sin(_time * 13.7 + 0.9);
      final shimmerL = _rng.nextDouble() * 0.22;
      final shimmerR = _rng.nextDouble() * 0.22;

      targetL = ((0.30 + 0.36 * beat + 0.18 * groove + shimmerL) * volFactor)
          .clamp(0.04, 0.98);
      targetR = ((0.28 +
                  0.34 * (0.5 + 0.5 * sin(_time * 6.8 + 0.45)) +
                  0.20 * (0.5 + 0.5 * cos(_time * 11.9)) +
                  shimmerR) *
              volFactor)
          .clamp(0.04, 0.98);
    } else if (widget.isBuffering) {
      final pulse = 0.14 + 0.08 * sin(_time * 5.0);
      targetL = pulse;
      targetR = pulse;
    }

    // Realistic VU ballistics: fast attack, warm damped decay
    _leftLevel += (targetL - _leftLevel) * (targetL > _leftLevel ? 0.34 : 0.14);
    _rightLevel +=
        (targetR - _rightLevel) * (targetR > _rightLevel ? 0.34 : 0.14);

    _leftPeak = max(_leftLevel, _leftPeak - 0.012);
    _rightPeak = max(_rightLevel, _rightPeak - 0.012);

    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onToggleMode,
      child: Tooltip(
        message: 'Toca para cambiar entre VU Analógico y LED',
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF101216),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF2B2F3A)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'STEREO VU METER',
                    style: TextStyle(
                      color: Color(0xFF9AA3B2),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E222B),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      widget.analogMode ? 'ANALOG' : 'LED PEAK',
                      style: const TextStyle(
                        color: Color(0xFFF5B942),
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (widget.analogMode)
                Row(
                  children: [
                    Expanded(
                      child: _AnalogDial(label: 'L', level: _leftLevel),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _AnalogDial(label: 'R', level: _rightLevel),
                    ),
                  ],
                )
              else
                Column(
                  children: [
                    _LedBarRow(
                        label: 'L', level: _leftLevel, peak: _leftPeak),
                    const SizedBox(height: 6),
                    _LedBarRow(
                        label: 'R', level: _rightLevel, peak: _rightPeak),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalogDial extends StatelessWidget {
  final String label;
  final double level;

  const _AnalogDial({required this.label, required this.level});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF332615), Color(0xFF21180D)],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF4A3B23)),
      ),
      child: CustomPaint(
        painter: _AnalogVuPainter(label: label, level: level),
      ),
    );
  }
}

class _AnalogVuPainter extends CustomPainter {
  final String label;
  final double level;

  const _AnalogVuPainter({required this.label, required this.level});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pivot = Offset(w * 0.5, h * 1.08);
    final arcR = min(w * 0.44, h * 0.88);

    // Scale arc (amber safe zone)
    final safeArc = Rect.fromCircle(center: pivot, radius: arcR);
    canvas.drawArc(
      safeArc,
      -pi * 0.80,
      pi * 0.42,
      false,
      Paint()
        ..color = const Color(0xFFF6C768).withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Red overload zone
    canvas.drawArc(
      safeArc,
      -pi * 0.38,
      pi * 0.18,
      false,
      Paint()
        ..color = const Color(0xFFE94B3C)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6,
    );

    // Tick marks
    for (int i = 0; i <= 8; i++) {
      final frac = i / 8.0;
      final a = -pi * 0.80 + frac * (pi * 0.60);
      final p1 = Offset(
        pivot.dx + cos(a) * (arcR - 5),
        pivot.dy + sin(a) * (arcR - 5),
      );
      final p2 = Offset(
        pivot.dx + cos(a) * (arcR + 1.5),
        pivot.dy + sin(a) * (arcR + 1.5),
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = frac > 0.72
              ? const Color(0xFFE94B3C)
              : const Color(0xFFF6C768).withValues(alpha: 0.85)
          ..strokeWidth = i % 2 == 0 ? 1.4 : 0.9,
      );
    }

    // Channel label
    final tp = TextPainter(
      text: TextSpan(
        text: '$label  VU',
        style: const TextStyle(
          color: Color(0xFFF3C66E),
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(8, h - 16));

    // Needle
    final needleAngle = -pi * 0.80 + level.clamp(0.0, 1.0) * (pi * 0.60);
    final needleTip = Offset(
      pivot.dx + cos(needleAngle) * (arcR + 2),
      pivot.dy + sin(needleAngle) * (arcR + 2),
    );
    canvas.drawLine(
      pivot,
      needleTip,
      Paint()
        ..color = const Color(0xFFFF6A45)
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    // Pivot cap
    canvas.drawCircle(
      Offset(w * 0.5, h - 2),
      5.5,
      Paint()..color = const Color(0xFF141210),
    );
  }

  @override
  bool shouldRepaint(covariant _AnalogVuPainter old) {
    return (old.level - level).abs() > 0.005 || old.label != label;
  }
}

class _LedBarRow extends StatelessWidget {
  final String label;
  final double level;
  final double peak;

  const _LedBarRow({
    required this.label,
    required this.level,
    required this.peak,
  });

  @override
  Widget build(BuildContext context) {
    const totalSegments = 16;
    final activeCount = (level * totalSegments).round();
    final peakIndex = (peak * totalSegments).round().clamp(0, totalSegments - 1);

    return Row(
      children: [
        SizedBox(
          width: 16,
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFFF5B942),
              fontSize: 11,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Row(
            children: List.generate(totalSegments, (index) {
              final isLit = index < activeCount;
              final isPeak = peak > 0.05 && index == peakIndex;

              Color segColor;
              if (index >= 13) {
                segColor = const Color(0xFFFF3B30);
              } else if (index >= 10) {
                segColor = const Color(0xFFFFB020);
              } else {
                segColor = const Color(0xFF28D17C);
              }

              return Expanded(
                child: Container(
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: (isLit || isPeak)
                        ? segColor
                        : segColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(2.5),
                    boxShadow: (isLit || isPeak)
                        ? [
                            BoxShadow(
                              color: segColor.withValues(alpha: 0.45),
                              blurRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );
  }
}
