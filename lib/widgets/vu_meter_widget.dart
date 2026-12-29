import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../theme/retro_theme.dart';

class _VuStateNotifier extends ChangeNotifier {
  double leftLevel = 0.0;
  double rightLevel = 0.0;
  double leftPeak = 0.0;
  double rightPeak = 0.0;

  bool get hasEnergy =>
      leftLevel > 0.004 ||
      rightLevel > 0.004 ||
      leftPeak > 0.004 ||
      rightPeak > 0.004;

  void notify() => notifyListeners();
}

final Map<String, TextPainter> _vuTextCache = <String, TextPainter>{};

TextPainter _cachedVuText(String text, TextStyle style) {
  final key =
      '$text|${style.fontSize?.toStringAsFixed(1)}|${style.color?.toARGB32()}|${style.fontWeight?.index}|${style.letterSpacing}';
  var tp = _vuTextCache[key];
  if (tp == null) {
    if (_vuTextCache.length >= 64) {
      _vuTextCache.clear();
    }
    tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    _vuTextCache[key] = tp;
  }
  return tp;
}

class VuMeterWidget extends StatefulWidget {
  final bool isPlaying;
  final bool isBuffering;
  final double volume; // 0..100
  final bool analogMode;
  final RetroThemeColors colors;
  final VoidCallback onToggleMode;
  final ValueListenable<(double, double)>? liveAudioLevels;
  final bool useRealAudioLevels;

  const VuMeterWidget({
    super.key,
    required this.isPlaying,
    required this.isBuffering,
    required this.volume,
    required this.analogMode,
    required this.colors,
    required this.onToggleMode,
    this.liveAudioLevels,
    this.useRealAudioLevels = false,
  });

  @override
  State<VuMeterWidget> createState() => _VuMeterWidgetState();
}

class _VuMeterWidgetState extends State<VuMeterWidget>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  final _VuStateNotifier _vu = _VuStateNotifier();
  final Random _rng = Random();
  Duration _lastPaintElapsed = Duration.zero;
  double _time = 0.0;
  bool _isAppResumed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker(_onTick);
    _syncTickerState();
  }

  @override
  void didUpdateWidget(covariant VuMeterWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTickerState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    _syncTickerState();
  }

  void _syncTickerState() {
    final shouldRun = _isAppResumed &&
        (widget.isPlaying || widget.isBuffering || _vu.hasEnergy);
    if (shouldRun && !_ticker.isActive) {
      _lastPaintElapsed = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastPaintElapsed = Duration.zero;
    }
  }

  void _onTick(Duration elapsed) {
    // Cap VU meter repaints to ~18 FPS (55 ms) — authentic damped analog needle feel with minimal GPU load.
    if (_lastPaintElapsed != Duration.zero &&
        (elapsed - _lastPaintElapsed).inMilliseconds < 55) {
      return;
    }
    _lastPaintElapsed = elapsed;
    _time = elapsed.inMilliseconds / 1000.0;

    final volFactor = (widget.volume / 100.0).clamp(0.0, 1.0);
    double targetL = 0.0;
    double targetR = 0.0;

    if (widget.isPlaying && !widget.isBuffering && volFactor > 0.01) {
      if (widget.useRealAudioLevels && widget.liveAudioLevels != null) {
        final (rawL, rawR) = widget.liveAudioLevels!.value;
        targetL = (rawL * (0.35 + 0.65 * volFactor)).clamp(0.02, 1.0);
        targetR = (rawR * (0.35 + 0.65 * volFactor)).clamp(0.02, 1.0);
      } else {
        final beat = 0.5 + 0.5 * sin(_time * 6.8);
        final groove = 0.5 + 0.5 * sin(_time * 13.7 + 0.9);
        final shimmerL = _rng.nextDouble() * 0.24;
        final shimmerR = _rng.nextDouble() * 0.24;

        targetL = ((0.30 + 0.36 * beat + 0.18 * groove + shimmerL) * volFactor)
            .clamp(0.04, 0.98);
        targetR = ((0.28 +
                    0.34 * (0.5 + 0.5 * sin(_time * 6.8 + 0.45)) +
                    0.20 * (0.5 + 0.5 * cos(_time * 11.9)) +
                    shimmerR) *
                volFactor)
            .clamp(0.04, 0.98);
      }
    } else if (widget.isBuffering) {
      final pulse = 0.14 + 0.08 * sin(_time * 5.0);
      targetL = pulse;
      targetR = pulse;
    }

    _vu.leftLevel +=
        (targetL - _vu.leftLevel) * (targetL > _vu.leftLevel ? 0.42 : 0.22);
    _vu.rightLevel +=
        (targetR - _vu.rightLevel) * (targetR > _vu.rightLevel ? 0.42 : 0.22);

    _vu.leftPeak = max(_vu.leftLevel, _vu.leftPeak - 0.024);
    _vu.rightPeak = max(_vu.rightLevel, _vu.rightPeak - 0.024);

    if (!widget.isPlaying && !widget.isBuffering && !_vu.hasEnergy) {
      _vu.leftLevel = 0.0;
      _vu.rightLevel = 0.0;
      _vu.leftPeak = 0.0;
      _vu.rightPeak = 0.0;
      _vu.notify();
      _ticker.stop();
      return;
    }

    _vu.notify();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _vu.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return GestureDetector(
      onTap: widget.onToggleMode,
      child: Tooltip(
        message: 'Toca para alternar entre VU Analógico y LED',
        child: RepaintBoundary(
          child: widget.analogMode
              ? _buildAnalogTwinBay(c)
              : _buildWideLedBay(c),
        ),
      ),
    );
  }

  /// Image 3 style: Twin dark fan-scale analog VU meters with center PEAK LED pillar.
  Widget _buildAnalogTwinBay(RetroThemeColors c) {
    return SizedBox(
      height: 78,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _AnalogFanDial(
              vu: _vu,
              isRightChannel: false,
              colors: c,
            ),
          ),
          // Center PEAK LED indicator column
          Container(
            width: 38,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: ListenableBuilder(
              listenable: _vu,
              builder: (_, __) => Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _PeakLedDot(active: _vu.leftPeak > 0.78, isDark: c.isDark),
                  Text(
                    'PEAK',
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                  _PeakLedDot(active: _vu.rightPeak > 0.78, isDark: c.isDark),
                ],
              ),
            ),
          ),
          Expanded(
            child: _AnalogFanDial(
              vu: _vu,
              isRightChannel: true,
              colors: c,
            ),
          ),
        ],
      ),
    );
  }

  /// Image 1 style: Wide horizontal dual-row LED bar VU meter with top/bottom dB scale.
  Widget _buildWideLedBay(RetroThemeColors c) {
    return Container(
      height: 78,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF15181E), Color(0xFF0A0C10)],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: c.isDark ? const Color(0xFF474E5B) : const Color(0xFF8C96A6),
          width: 1.4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _WideLedVuPainter(
          vu: _vu,
          safeColor: c.vuSafeColor,
          dangerColor: c.vuDangerColor,
        ),
      ),
    );
  }
}

class _PeakLedDot extends StatelessWidget {
  final bool active;
  final bool isDark;

  const _PeakLedDot({required this.active, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: active
              ? const [Color(0xFFFF7A70), Color(0xFFE5241D)]
              : isDark
                  ? const [Color(0xFF565E6B), Color(0xFF232831)]
                  : const [Color(0xFFFFFFFF), Color(0xFFA8B1BE)],
        ),
        border: Border.all(
          color: isDark ? const Color(0xFF12151B) : const Color(0xFF8F9AA9),
          width: 1.2,
        ),
        boxShadow: active
            ? [
                BoxShadow(
                  color: const Color(0xFFFF3B30).withValues(alpha: 0.85),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }
}

class _AnalogFanDial extends StatelessWidget {
  final _VuStateNotifier vu;
  final bool isRightChannel;
  final RetroThemeColors colors;

  const _AnalogFanDial({
    required this.vu,
    required this.isRightChannel,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0E141A), Color(0xFF161E27), Color(0xFF0A0E13)],
        ),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: colors.isDark
              ? const Color(0xFF424A59)
              : const Color(0xFF9EA8B8),
          width: 1.4,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black38,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: CustomPaint(
          painter: _AnalogFanVuPainter(
            vu: vu,
            isRightChannel: isRightChannel,
            safeColor: colors.vuSafeColor,
            midColor: colors.vuMidColor,
            dangerColor: colors.vuDangerColor,
            isDark: colors.isDark,
          ),
        ),
      ),
    );
  }
}

class _AnalogFanVuPainter extends CustomPainter {
  final _VuStateNotifier vu;
  final bool isRightChannel;
  final Color safeColor;
  final Color midColor;
  final Color dangerColor;
  final bool isDark;

  _AnalogFanVuPainter({
    required this.vu,
    required this.isRightChannel,
    required this.safeColor,
    required this.midColor,
    required this.dangerColor,
    required this.isDark,
  }) : super(repaint: vu);

  @override
  void paint(Canvas canvas, Size size) {
    final level = isRightChannel ? vu.rightLevel : vu.leftLevel;
    final w = size.width;
    final h = size.height;
    final pivot = Offset(w * 0.5, h * 1.18);
    final outerR = min(w * 0.58, h * 0.94);
    final innerR = outerR * 0.60;

    // Fan radial bars like Image 3 (20..0..+6 dB)
    const tickCount = 24;
    const startA = -pi * 0.80;
    const sweepA = pi * 0.60;
    final tickPaint = Paint();

    for (int i = 0; i <= tickCount; i++) {
      final frac = i / tickCount;
      final a = startA + frac * sweepA;
      final isDanger = frac >= 0.70;
      final isMid = frac >= 0.56 && frac < 0.70;
      final tickColor = isDanger
          ? dangerColor
          : (isMid ? midColor : safeColor);
      final isMajor = i % 3 == 0;
      final r1 = isMajor ? innerR : (innerR + (outerR - innerR) * 0.28);

      tickPaint
        ..color = tickColor.withValues(alpha: isMajor ? 0.92 : 0.62)
        ..strokeWidth = isMajor ? 1.7 : 1.0;

      canvas.drawLine(
        Offset(pivot.dx + cos(a) * r1, pivot.dy + sin(a) * r1),
        Offset(pivot.dx + cos(a) * outerR, pivot.dy + sin(a) * outerR),
        tickPaint,
      );
    }

    // Smooth curved lower accent arc
    final arcRect = Rect.fromCircle(center: pivot, radius: innerR * 0.92);
    canvas.drawArc(
      arcRect,
      startA,
      sweepA * 0.70,
      false,
      Paint()
        ..color = safeColor.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawArc(
      arcRect,
      startA + sweepA * 0.70,
      sweepA * 0.30,
      false,
      Paint()
        ..color = dangerColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // Top dB labels (-20, 5, 0, +3, +6) using cached TextPainters
    final labels = [
      (0.06, '20', safeColor),
      (0.28, '5', safeColor),
      (0.48, '2', safeColor),
      (0.68, '0', midColor),
      (0.84, '3', dangerColor),
      (0.95, '+6', dangerColor),
    ];
    for (final (frac, text, col) in labels) {
      final x = w * (0.06 + frac * 0.86);
      final tp = _cachedVuText(
        text,
        TextStyle(
          color: col.withValues(alpha: 0.92),
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
        ),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, 4));
    }

    // Center bottom label ("VU" in dark, "dB" in light — matching Image 3!)
    final badgeTp = _cachedVuText(
      isDark ? 'VU' : 'dB',
      TextStyle(
        color: isDark
            ? const Color(0xFFD6E2EA)
            : safeColor.withValues(alpha: 0.95),
        fontSize: 10.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 1.0,
      ),
    );
    badgeTp.paint(canvas, Offset(w * 0.5 - badgeTp.width / 2, h - 18));

    // Luminous white needle with soft glow
    final needleA = startA + level.clamp(0.0, 1.0) * sweepA;
    final tip = Offset(
      pivot.dx + cos(needleA) * (outerR + 3),
      pivot.dy + sin(needleA) * (outerR + 3),
    );
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = 3.8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      pivot,
      tip,
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // Subtle top glass reflection
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.22),
      Paint()..color = Colors.white.withValues(alpha: 0.045),
    );
  }

  @override
  bool shouldRepaint(covariant _AnalogFanVuPainter old) {
    return old.isDark != isDark ||
        old.safeColor != safeColor ||
        old.isRightChannel != isRightChannel;
  }
}

class _WideLedVuPainter extends CustomPainter {
  final _VuStateNotifier vu;
  final Color safeColor;
  final Color dangerColor;

  _WideLedVuPainter({
    required this.vu,
    required this.safeColor,
    required this.dangerColor,
  }) : super(repaint: vu);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const leftPad = 24.0;
    final barW = w - leftPad - 6;

    // dB scale ticks (Image 1 style)
    const ticks = [
      (0.04, '-20', false),
      (0.14, '15', false),
      (0.24, '10', false),
      (0.34, '7', false),
      (0.46, '4', false),
      (0.54, '3', false),
      (0.64, '1', false),
      (0.71, '0', true),
      (0.78, '1', true),
      (0.86, '3', true),
      (0.92, '4', true),
      (0.98, '+7', true),
    ];

    const leftStyle = TextStyle(
      color: Color(0xFFD2DAE6),
      fontSize: 8.5,
      fontWeight: FontWeight.w800,
    );
    _cachedVuText('dB', leftStyle).paint(canvas, const Offset(2, 0));
    _cachedVuText('L', leftStyle).paint(canvas, Offset(2, h * 0.25));
    _cachedVuText('VU', leftStyle).paint(canvas, Offset(2, h * 0.44));
    _cachedVuText('R', leftStyle).paint(canvas, Offset(2, h * 0.63));
    _cachedVuText('dB', leftStyle).paint(canvas, Offset(2, h - 11));

    final gridPaint = Paint()..strokeWidth = 0.9;
    for (final (frac, label, isRed) in ticks) {
      final x = leftPad + frac * barW;
      final col = isRed ? dangerColor : const Color(0xFFD2DAE6);

      gridPaint.color = col.withValues(alpha: isRed ? 0.45 : 0.28);
      canvas.drawLine(Offset(x, 12), Offset(x, h - 12), gridPaint);

      final tp = _cachedVuText(
        label,
        TextStyle(color: col, fontSize: 8, fontWeight: FontWeight.w800),
      );
      tp.paint(canvas, Offset(x - tp.width / 2, 0));
      tp.paint(canvas, Offset(x - tp.width / 2, h - 11));
    }

    // Draw L and R segmented LED rows (24 segments)
    _drawLedRow(
      canvas,
      leftPad,
      h * 0.25,
      barW,
      10,
      vu.leftLevel,
      vu.leftPeak,
    );
    _drawLedRow(
      canvas,
      leftPad,
      h * 0.61,
      barW,
      10,
      vu.rightLevel,
      vu.rightPeak,
    );
  }

  void _drawLedRow(
    Canvas canvas,
    double x,
    double y,
    double width,
    double height,
    double level,
    double peak,
  ) {
    const segments = 24;
    const gap = 2.0;
    final segW = (width - gap * (segments - 1)) / segments;
    final litCount = (level * segments).round();
    final peakIdx = (peak * segments).round().clamp(0, segments - 1);
    final segPaint = Paint();

    for (int i = 0; i < segments; i++) {
      final isRedZone = i >= 17; // 0 dB and above
      final baseColor = isRedZone ? dangerColor : safeColor;
      final active = i < litCount || (peak > 0.06 && i == peakIdx);
      final sx = x + i * (segW + gap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(sx, y, segW, height),
        const Radius.circular(1.5),
      );
      segPaint.color = active ? baseColor : baseColor.withValues(alpha: 0.14);
      canvas.drawRRect(rect, segPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _WideLedVuPainter old) {
    return old.safeColor != safeColor || old.dangerColor != dangerColor;
  }
}
