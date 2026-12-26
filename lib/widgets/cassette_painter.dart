import 'dart:math';
import 'package:flutter/material.dart';
import '../models/cassette_skin.dart';

class CassettePainter extends CustomPainter {
  static final Map<String, TextPainter> _textCache = <String, TextPainter>{};

  final CassetteSkin skin;
  final String title;
  final String subtitle;
  final bool isSideB;
  final bool isStream;
  final double progress; // 0.0 to 1.0
  final double leftReelAngle;
  final double rightReelAngle;
  final bool isPlaying;
  final double Function()? progressGetter;
  final double Function()? leftAngleGetter;
  final double Function()? rightAngleGetter;

  const CassettePainter({
    required this.skin,
    required this.title,
    required this.subtitle,
    required this.isSideB,
    required this.isStream,
    required this.progress,
    required this.leftReelAngle,
    required this.rightReelAngle,
    required this.isPlaying,
    this.progressGetter,
    this.leftAngleGetter,
    this.rightAngleGetter,
    super.repaint,
  });

  double get _effectiveProgress => (progressGetter?.call() ?? progress).clamp(0.0, 1.0);
  double get _effectiveLeftAngle => leftAngleGetter?.call() ?? leftReelAngle;
  double get _effectiveRightAngle => rightAngleGetter?.call() ?? rightReelAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final shellRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      Radius.circular(w * 0.038),
    );

    // 1. Optional neon glow
    if (skin.hasNeonGlow) {
      final glowPaint = Paint()
        ..color = skin.labelAccent.withValues(alpha: isPlaying ? 0.34 : 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
      canvas.drawRRect(shellRect, glowPaint);
    }

    // 2. Outer shell body
    final shellPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: skin.hasMetallicSheen
            ? [
                skin.shellPrimary,
                Color.lerp(skin.shellPrimary, Colors.white, 0.08)!,
                skin.shellSecondary,
              ]
            : [skin.shellPrimary, skin.shellSecondary],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRRect(shellRect, shellPaint);

    // Subtle molded rib texture along outer rim
    final borderPaint = Paint()
      ..color = skin.shellBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.4, w * 0.005);
    canvas.drawRRect(shellRect.deflate(1), borderPaint);

    // Inner molded recess line
    final innerRim = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.025, h * 0.04, w * 0.95, h * 0.92),
      Radius.circular(w * 0.024),
    );
    canvas.drawRRect(
      innerRim,
      Paint()
        ..color = Colors.white.withValues(alpha: skin.isTranslucent ? 0.15 : 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Reel centers and physically accurate radii (area conservation)
    final leftCenter = Offset(w * 0.315, h * 0.50);
    final rightCenter = Offset(w * 0.685, h * 0.50);
    final hubRadius = h * 0.105;
    final minTapeRadius = hubRadius * 1.18;
    final maxTapeRadius = h * 0.255;

    final p = _effectiveProgress;
    final leftTapeRadius = sqrt(
      minTapeRadius * minTapeRadius +
          (1.0 - p) * (maxTapeRadius * maxTapeRadius - minTapeRadius * minTapeRadius),
    );
    final rightTapeRadius = sqrt(
      minTapeRadius * minTapeRadius +
          p * (maxTapeRadius * maxTapeRadius - minTapeRadius * minTapeRadius),
    );

    // 3. If translucent shell, draw visible internal spools & guide rollers first
    if (skin.isTranslucent) {
      _drawTranslucentInternals(
        canvas,
        w,
        h,
        leftCenter,
        rightCenter,
        leftTapeRadius,
        rightTapeRadius,
        hubRadius,
      );
    }

    // 4. Sticker label
    _drawLabel(canvas, w, h);

    // 5. Center transparent viewing window + magnetic tape packs + rotating hubs
    _drawWindowAndReels(
      canvas,
      w,
      h,
      leftCenter,
      rightCenter,
      leftTapeRadius,
      rightTapeRadius,
      hubRadius,
    );

    // 6. Bottom trapezoid head-bridge + alignment pins + visible tape strip
    _drawBottomBridge(canvas, w, h);

    // 7. Corner metallic screws
    final screwOffsetX = w * 0.048;
    final screwOffsetY = h * 0.078;
    final screwR = w * 0.015;
    _drawScrew(canvas, Offset(screwOffsetX, screwOffsetY), screwR);
    _drawScrew(canvas, Offset(w - screwOffsetX, screwOffsetY), screwR);
    _drawScrew(canvas, Offset(screwOffsetX, h - screwOffsetY), screwR);
    _drawScrew(canvas, Offset(w - screwOffsetX, h - screwOffsetY), screwR);
    _drawScrew(canvas, Offset(w * 0.5, h * 0.895), screwR * 0.85);
  }

  void _drawTranslucentInternals(
    Canvas canvas,
    double w,
    double h,
    Offset leftCenter,
    Offset rightCenter,
    double leftTapeR,
    double rightTapeR,
    double hubR,
  ) {
    final slipRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.07, h * 0.11, w * 0.86, h * 0.68),
      Radius.circular(w * 0.02),
    );
    canvas.drawRRect(
      slipRect,
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );

    final ghostTapePaint = Paint()..color = skin.tapeColor.withValues(alpha: 0.88);
    canvas.drawCircle(leftCenter, leftTapeR, ghostTapePaint);
    canvas.drawCircle(rightCenter, rightTapeR, ghostTapePaint);

    final rollerPaint = Paint()..color = const Color(0xFFD8E0E8);
    final rollerCenterPaint = Paint()..color = const Color(0xFF475361);
    final leftRoller = Offset(w * 0.13, h * 0.80);
    final rightRoller = Offset(w * 0.87, h * 0.80);
    canvas.drawCircle(leftRoller, h * 0.045, rollerPaint);
    canvas.drawCircle(leftRoller, h * 0.018, rollerCenterPaint);
    canvas.drawCircle(rightRoller, h * 0.045, rollerPaint);
    canvas.drawCircle(rightRoller, h * 0.018, rollerCenterPaint);

    final tapeLinePaint = Paint()
      ..color = skin.tapeColor.withValues(alpha: 0.9)
      ..strokeWidth = max(1.5, h * 0.012);
    canvas.drawLine(
      Offset(leftCenter.dx - leftTapeR * 0.85, leftCenter.dy + leftTapeR * 0.45),
      leftRoller,
      tapeLinePaint,
    );
    canvas.drawLine(
      Offset(rightCenter.dx + rightTapeR * 0.85, rightCenter.dy + rightTapeR * 0.45),
      rightRoller,
      tapeLinePaint,
    );

    canvas.drawCircle(
      leftCenter,
      hubR,
      Paint()..color = Colors.white.withValues(alpha: 0.15),
    );
    canvas.drawCircle(
      rightCenter,
      hubR,
      Paint()..color = Colors.white.withValues(alpha: 0.15),
    );
  }

  void _drawLabel(Canvas canvas, double w, double h) {
    final labelRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.072, h * 0.088, w * 0.856, h * 0.625),
      Radius.circular(w * 0.022),
    );

    canvas.save();
    canvas.clipRRect(labelRect);

    // Label base
    canvas.drawRRect(
      labelRect,
      Paint()..color = skin.labelBackground,
    );

    // Top color band & thin secondary stripe (classic 1986 Maxell racing stripes)
    final topBandH = h * 0.082;
    canvas.drawRect(
      Rect.fromLTWH(w * 0.072, h * 0.088, w * 0.856, topBandH),
      Paint()..color = skin.labelAccent,
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.072, h * 0.088 + topBandH, w * 0.856, h * 0.018),
      Paint()..color = skin.labelSecondaryAccent,
    );
    if (skin.windowStyle == CassetteWindowStyle.maxellWide) {
      // Signature thin parallel accent pinstripe from 1986 Maxell series
      canvas.drawRect(
        Rect.fromLTWH(
          w * 0.072,
          h * 0.088 + topBandH + h * 0.025,
          w * 0.856,
          h * 0.009,
        ),
        Paint()..color = skin.labelAccent.withValues(alpha: 0.72),
      );
    }

    // Subtle ruled writing lines in upper title zone
    final linePaint = Paint()
      ..color = skin.labelText.withValues(alpha: 0.16)
      ..strokeWidth = 0.9;
    canvas.drawLine(
      Offset(w * 0.11, h * 0.278),
      Offset(w * 0.89, h * 0.278),
      linePaint,
    );
    canvas.drawLine(
      Offset(w * 0.11, h * 0.345),
      Offset(w * 0.89, h * 0.345),
      linePaint,
    );

    // Bottom colored footer bar inside label
    canvas.drawRect(
      Rect.fromLTWH(w * 0.072, h * 0.648, w * 0.856, h * 0.068),
      Paint()..color = skin.labelSecondaryAccent.withValues(alpha: 0.9),
    );

    // Side badge (A / B)
    final sideBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.095, h * 0.215, w * 0.078, h * 0.11),
      Radius.circular(w * 0.01),
    );
    canvas.drawRRect(
      sideBox,
      Paint()..color = skin.labelAccent,
    );
    _paintText(
      canvas,
      isSideB ? 'B' : 'A',
      Offset(w * 0.095, h * 0.222),
      w * 0.078,
      TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.072,
        letterSpacing: 0.5,
      ),
      align: TextAlign.center,
    );

    // Top band brand header text
    _paintText(
      canvas,
      isStream ? 'LIVE FM · ${skin.brandHeader}' : skin.brandHeader,
      Offset(w * 0.10, h * 0.104),
      w * 0.58,
      TextStyle(
        color: Colors.white.withValues(alpha: 0.96),
        fontWeight: FontWeight.w900,
        fontSize: h * 0.043,
        letterSpacing: 1.3,
      ),
    );

    // Tape type badge on right of top band
    _paintText(
      canvas,
      skin.typeBadge,
      Offset(w * 0.68, h * 0.098),
      w * 0.22,
      TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.054,
        letterSpacing: 1.0,
      ),
      align: TextAlign.right,
    );

    // Handwritten / typewriter track title & subtitle
    _paintText(
      canvas,
      title.isEmpty ? 'SIN CASSETTE CARGADO' : title,
      Offset(w * 0.195, h * 0.205),
      w * 0.70,
      TextStyle(
        color: skin.labelText,
        fontWeight: FontWeight.w700,
        fontSize: h * 0.062,
        fontFamily: 'monospace',
        letterSpacing: -0.2,
      ),
      maxLines: 1,
    );

    _paintText(
      canvas,
      subtitle.isEmpty ? 'Elige un archivo local o emisora' : subtitle,
      Offset(w * 0.195, h * 0.285),
      w * 0.70,
      TextStyle(
        color: skin.labelText.withValues(alpha: 0.74),
        fontWeight: FontWeight.w500,
        fontSize: h * 0.046,
        fontFamily: 'monospace',
      ),
      maxLines: 1,
    );

    // Footer bias text
    _paintText(
      canvas,
      skin.biasText,
      Offset(w * 0.10, h * 0.660),
      w * 0.80,
      TextStyle(
        color: Colors.white.withValues(alpha: 0.92),
        fontWeight: FontWeight.w700,
        fontSize: h * 0.036,
        letterSpacing: 1.1,
      ),
      align: TextAlign.center,
    );

    canvas.restore();

    // Thin edge around label
    canvas.drawRRect(
      labelRect,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  void _drawWindowAndReels(
    Canvas canvas,
    double w,
    double h,
    Offset leftCenter,
    Offset rightCenter,
    double leftTapeR,
    double rightTapeR,
    double hubR,
  ) {
    final (outerRect, innerRect, outerRadius, innerRadius) =
        switch (skin.windowStyle) {
      CassetteWindowStyle.maxellWide => (
          Rect.fromLTWH(w * 0.145, h * 0.365, w * 0.71, h * 0.27),
          Rect.fromLTWH(w * 0.16, h * 0.38, w * 0.68, h * 0.24),
          h * 0.055,
          h * 0.045,
        ),
      CassetteWindowStyle.vintageRect => (
          Rect.fromLTWH(w * 0.21, h * 0.385, w * 0.58, h * 0.23),
          Rect.fromLTWH(w * 0.225, h * 0.40, w * 0.55, h * 0.20),
          h * 0.025,
          h * 0.018,
        ),
      CassetteWindowStyle.classicOval => (
          Rect.fromLTWH(w * 0.19, h * 0.375, w * 0.62, h * 0.25),
          Rect.fromLTWH(w * 0.205, h * 0.39, w * 0.59, h * 0.22),
          h * 0.115,
          h * 0.10,
        ),
    };

    final windowOuter = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(outerRadius),
    );
    canvas.drawRRect(
      windowOuter,
      Paint()..color = skin.shellSecondary,
    );
    canvas.drawRRect(
      windowOuter,
      Paint()
        ..color = skin.shellBorder.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    final cavity = RRect.fromRectAndRadius(
      innerRect,
      Radius.circular(innerRadius),
    );

    canvas.save();
    canvas.clipRRect(cavity);

    canvas.drawRRect(
      cavity,
      Paint()..color = skin.windowBackground,
    );

    // Draw left and right magnetic tape packs
    _drawTapeSpool(canvas, leftCenter, leftTapeR, hubR);
    _drawTapeSpool(canvas, rightCenter, rightTapeR, hubR);

    // Center window scale markings between hubs (100 · 50 · 0)
    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..strokeWidth = 1.1;
    for (int i = 0; i <= 8; i++) {
      final x = w * 0.415 + (w * 0.17) * (i / 8.0);
      final isMajor = i % 2 == 0;
      canvas.drawLine(
        Offset(x, h * 0.435),
        Offset(x, h * (isMajor ? 0.475 : 0.458)),
        tickPaint,
      );
    }

    // Center progress indicator bar inside window
    final meterW = w * 0.16;
    final meterX = w * 0.42;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(meterX, h * 0.548, meterW, h * 0.018),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.16),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(meterX, h * 0.548, meterW * _effectiveProgress, h * 0.018),
        const Radius.circular(2),
      ),
      Paint()..color = skin.labelAccent,
    );

    // Rotating cassette hubs
    _drawHub(canvas, leftCenter, hubR, _effectiveLeftAngle);
    _drawHub(canvas, rightCenter, hubR, _effectiveRightAngle);

    // Diagonal acrylic glass glare
    final glarePath = Path()
      ..moveTo(w * 0.24, innerRect.top)
      ..lineTo(w * 0.40, innerRect.top)
      ..lineTo(w * 0.28, innerRect.bottom)
      ..lineTo(w * 0.16, innerRect.bottom)
      ..close();
    canvas.drawPath(
      glarePath,
      Paint()..color = Colors.white.withValues(alpha: 0.07),
    );

    final glarePath2 = Path()
      ..moveTo(w * 0.56, innerRect.top)
      ..lineTo(w * 0.62, innerRect.top)
      ..lineTo(w * 0.50, innerRect.bottom)
      ..lineTo(w * 0.44, innerRect.bottom)
      ..close();
    canvas.drawPath(
      glarePath2,
      Paint()..color = Colors.white.withValues(alpha: 0.045),
    );

    canvas.restore();
  }

  void _drawTapeSpool(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double hubRadius,
  ) {
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()..color = skin.tapeColor,
    );

    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    for (double r = hubRadius + 3.5; r < outerRadius - 1.5; r += 4.2) {
      canvas.drawCircle(center, r, ringPaint);
    }

    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _drawHub(Canvas canvas, Offset center, double radius, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()..color = skin.hubColor,
    );

    canvas.drawCircle(
      Offset.zero,
      radius * 0.82,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.12,
    );

    canvas.drawCircle(
      Offset.zero,
      radius * 0.64,
      Paint()..color = skin.hubTeethColor,
    );

    final toothPaint = Paint()..color = skin.hubColor;
    for (int i = 0; i < 6; i++) {
      final a = (pi * 2 / 6) * i;
      canvas.save();
      canvas.rotate(a);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(radius * 0.56, 0),
            width: radius * 0.28,
            height: radius * 0.17,
          ),
          Radius.circular(radius * 0.04),
        ),
        toothPaint,
      );
      canvas.restore();
    }

    canvas.drawCircle(
      Offset(radius * 0.84, 0),
      radius * 0.09,
      Paint()..color = skin.labelAccent,
    );

    canvas.restore();
  }

  void _drawBottomBridge(Canvas canvas, double w, double h) {
    final bridgePath = Path()
      ..moveTo(w * 0.18, h)
      ..lineTo(w * 0.23, h * 0.76)
      ..lineTo(w * 0.77, h * 0.76)
      ..lineTo(w * 0.82, h)
      ..close();

    canvas.drawPath(
      bridgePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            skin.shellPrimary.withValues(alpha: 0.96),
            skin.shellSecondary,
          ],
        ).createShader(Rect.fromLTWH(w * 0.18, h * 0.76, w * 0.64, h * 0.24)),
    );

    canvas.drawPath(
      bridgePath,
      Paint()
        ..color = skin.shellBorder.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );

    canvas.drawRect(
      Rect.fromLTWH(w * 0.34, h * 0.955, w * 0.32, h * 0.036),
      Paint()..color = skin.tapeColor,
    );

    final holePaint = Paint()..color = const Color(0xFF0A0A0D);
    final holeBorder = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final holes = [
      Offset(w * 0.285, h * 0.87),
      Offset(w * 0.715, h * 0.87),
    ];
    for (final pt in holes) {
      canvas.drawCircle(pt, h * 0.043, holePaint);
      canvas.drawCircle(pt, h * 0.043, holeBorder);
    }

    final leftSlot = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.385, h * 0.885),
        width: w * 0.032,
        height: h * 0.058,
      ),
      const Radius.circular(3),
    );
    final rightSlot = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.615, h * 0.885),
        width: w * 0.032,
        height: h * 0.058,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(leftSlot, holePaint);
    canvas.drawRRect(rightSlot, holePaint);
  }

  void _drawScrew(Canvas canvas, Offset center, double radius) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            skin.screwColor,
            skin.screwColor.withValues(alpha: 0.45),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final slotPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.65)
      ..strokeWidth = max(1.0, radius * 0.26)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx - radius * 0.55, center.dy - radius * 0.55),
      Offset(center.dx + radius * 0.55, center.dy + radius * 0.55),
      slotPaint,
    );
    canvas.drawLine(
      Offset(center.dx + radius * 0.55, center.dy - radius * 0.55),
      Offset(center.dx - radius * 0.55, center.dy + radius * 0.55),
      slotPaint,
    );
  }

  void _paintText(
    Canvas canvas,
    String text,
    Offset offset,
    double maxWidth,
    TextStyle style, {
    TextAlign align = TextAlign.left,
    int maxLines = 1,
  }) {
    final key =
        '$text|${maxWidth.round()}|${style.fontSize?.toStringAsFixed(1)}|${style.color?.toARGB32()}|${style.fontWeight?.index}|${style.fontFamily}|${align.index}|$maxLines';
    var tp = _textCache[key];
    if (tp == null) {
      if (_textCache.length >= 64) {
        _textCache.clear();
      }
      tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textAlign: align,
        maxLines: maxLines,
        ellipsis: '…',
      )..layout(minWidth: maxWidth, maxWidth: maxWidth);
      _textCache[key] = tp;
    }
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant CassettePainter old) {
    return old.skin.id != skin.id ||
        old.title != title ||
        old.subtitle != subtitle ||
        old.isSideB != isSideB ||
        old.isStream != isStream ||
        (old.progress - progress).abs() > 0.0005 ||
        (old.leftReelAngle - leftReelAngle).abs() > 0.002 ||
        (old.rightReelAngle - rightReelAngle).abs() > 0.002 ||
        old.isPlaying != isPlaying;
  }
}
