import 'dart:math';
import 'package:flutter/material.dart';
import '../models/cassette_skin.dart';

/// Photorealistic vintage audio cassette painter with 3D molded shells,
/// crystal-clear internal mechanics (slip sheets, full tape reels, guide rollers),
/// period-accurate chamfered paper labels, white ruled INDEX writing strips
/// with ballpoint-pen handwriting (`CassetteHand`), white-backed `100 50 0`
/// tape window gauge, 3D 6-spline hubs, felt pressure pad, and recessed screws.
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

  double get _effectiveProgress =>
      (progressGetter?.call() ?? progress).clamp(0.0, 1.0);
  double get _effectiveLeftAngle => leftAngleGetter?.call() ?? leftReelAngle;
  double get _effectiveRightAngle => rightAngleGetter?.call() ?? rightReelAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final outerRadius = Radius.circular(w * 0.036);
    final shellRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, w, h),
      outerRadius,
    );

    // 1. Optional neon halo
    if (skin.hasNeonGlow) {
      canvas.drawRRect(
        shellRect,
        Paint()
          ..color = skin.labelAccent.withValues(alpha: isPlaying ? 0.30 : 0.14)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }

    // Reel centers & physically conserved-area tape radii
    final leftCenter = Offset(w * 0.315, h * 0.495);
    final rightCenter = Offset(w * 0.685, h * 0.495);
    final hubRadius = h * 0.102;
    final minTapeRadius = hubRadius * 1.16;
    final maxTapeRadius = h * 0.248;

    final p = _effectiveProgress;
    final leftTapeRadius = sqrt(
      minTapeRadius * minTapeRadius +
          (1.0 - p) *
              (maxTapeRadius * maxTapeRadius - minTapeRadius * minTapeRadius),
    );
    final rightTapeRadius = sqrt(
      minTapeRadius * minTapeRadius +
          p * (maxTapeRadius * maxTapeRadius - minTapeRadius * minTapeRadius),
    );

    // 2. Molded 3D cassette shell casing (with realistic bevels, shoulders & texture)
    _drawMoldedShell(canvas, w, h, shellRect);

    // 3. Translucent / crystal-clear polycarbonate internals (slip sheet, full spools, rollers, ribs)
    if (skin.isTranslucent) {
      _drawTranslucentInternals(
        canvas,
        w,
        h,
        shellRect,
        leftCenter,
        rightCenter,
        leftTapeRadius,
        rightTapeRadius,
        hubRadius,
      );
    }

    // 4. Period-accurate paper sticker label + white ruled INDEX handwritten strip
    _drawLabel(canvas, w, h);

    // 5. Recessed center viewing window, white-backed 100-50-0 gauge, wound tape & 3D hubs
    if (skin.labelStyle == CassetteLabelStyle.crystalClear) {
      _drawClearWindowOverlay(
        canvas,
        w,
        h,
        leftCenter,
        rightCenter,
        leftTapeRadius,
        rightTapeRadius,
        hubRadius,
      );
    } else {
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
    }

    // 6. Molded bottom trapezoid head-bridge, capstan holes, felt pressure pad & exposed tape
    _drawBottomBridge(canvas, w, h);

    // 7. Recessed Phillips-head screws (4 corners + 1 bottom center)
    final screwX = w * 0.048;
    final screwY = h * 0.076;
    final screwR = w * 0.0155;
    _drawScrew(canvas, Offset(screwX, screwY), screwR, 0.25);
    _drawScrew(canvas, Offset(w - screwX, screwY), screwR, 0.85);
    _drawScrew(canvas, Offset(screwX, h - screwY), screwR, 1.30);
    _drawScrew(canvas, Offset(w - screwX, h - screwY), screwR, 0.55);
    _drawScrew(canvas, Offset(w * 0.5, h * 0.842), screwR * 0.82, 0.42);
  }

  void _drawMoldedShell(Canvas canvas, double w, double h, RRect shellRect) {
    // Base molded plastic gradient
    final shellPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: skin.isTranslucent
            ? [
                skin.shellPrimary.withValues(alpha: 0.72),
                Color.lerp(skin.shellPrimary, Colors.white, 0.20)!
                    .withValues(alpha: 0.58),
                skin.shellSecondary.withValues(alpha: 0.84),
              ]
            : skin.hasMetallicSheen
                ? [
                    Color.lerp(skin.shellPrimary, Colors.white, 0.08)!,
                    skin.shellPrimary,
                    Color.lerp(skin.shellPrimary, Colors.white, 0.11)!,
                    skin.shellSecondary,
                  ]
                : [
                    Color.lerp(skin.shellPrimary, Colors.white, 0.07)!,
                    skin.shellPrimary,
                    skin.shellSecondary,
                  ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRRect(shellRect, shellPaint);

    canvas.save();
    canvas.clipRRect(shellRect);

    // Subtle micro-textured matte border grip (real ABS plastic perimeter feel)
    if (!skin.isTranslucent) {
      final rimBand = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.022, h * 0.036, w * 0.956, h * 0.928),
        Radius.circular(w * 0.024),
      );
      canvas.drawRRect(
        rimBand,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.14)
          ..style = PaintingStyle.stroke
          ..strokeWidth = max(2.0, w * 0.012),
      );

      // Fine molded vertical grip ribs along outer side edges
      final ribPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.045)
        ..strokeWidth = 0.8;
      for (int i = 0; i < 9; i++) {
        final ry = h * (0.20 + i * 0.055);
        canvas.drawLine(Offset(w * 0.012, ry), Offset(w * 0.042, ry), ribPaint);
        canvas.drawLine(
          Offset(w * 0.958, ry),
          Offset(w * 0.988, ry),
          ribPaint,
        );
      }
    }

    // Authentic lower side stepped notches (shoulder cutouts on real cassette shells)
    final notchPaint = Paint()
      ..color = Colors.black.withValues(alpha: skin.isTranslucent ? 0.22 : 0.34);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.76, w * 0.014, h * 0.14), notchPaint);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.986, h * 0.76, w * 0.014, h * 0.14),
      notchPaint,
    );

    // Top-edge write-protect tab recesses
    final tabPaint = Paint()
      ..color = Colors.black.withValues(alpha: skin.isTranslucent ? 0.28 : 0.42);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.11, 0, w * 0.055, h * 0.022),
        const Radius.circular(2),
      ),
      tabPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.835, 0, w * 0.055, h * 0.022),
        const Radius.circular(2),
      ),
      tabPaint,
    );

    // 3D top-left specular bevel & bottom-right shadow bevel
    final topHighlight = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: skin.isTranslucent ? 0.42 : 0.16),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.08));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.08), topHighlight);

    final bottomShade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [
          Colors.black.withValues(alpha: 0.32),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, h * 0.92, w, h * 0.08));
    canvas.drawRect(Rect.fromLTWH(0, h * 0.92, w, h * 0.08), bottomShade);

    // Subtle embossed side numerals (1 / 2) molded into lower shell corners
    if (!skin.isTranslucent && w >= 180) {
      final embossText = isSideB ? '2' : '1';
      final embossStyle = TextStyle(
        color: Colors.white.withValues(alpha: 0.13),
        fontSize: h * 0.078,
        fontWeight: FontWeight.w900,
      );
      _paintText(
        canvas,
        embossText,
        Offset(w * 0.088, h * 0.775),
        w * 0.08,
        embossStyle,
      );
      _paintText(
        canvas,
        embossText,
        Offset(w * 0.832, h * 0.775),
        w * 0.08,
        embossStyle,
        align: TextAlign.right,
      );
    }

    canvas.restore();

    // Outer crisp shell edge
    canvas.drawRRect(
      shellRect.deflate(0.8),
      Paint()
        ..color = skin.shellBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.3, w * 0.0042),
    );

    // Recessed inner molding ridge
    final innerRim = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.028, h * 0.042, w * 0.944, h * 0.916),
      Radius.circular(w * 0.022),
    );
    canvas.drawRRect(
      innerRim,
      Paint()
        ..color = Colors.white.withValues(alpha: skin.isTranslucent ? 0.35 : 0.07)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  void _drawTranslucentInternals(
    Canvas canvas,
    double w,
    double h,
    RRect shellRect,
    Offset leftCenter,
    Offset rightCenter,
    double leftTapeR,
    double rightTapeR,
    double hubR,
  ) {
    canvas.save();
    canvas.clipRRect(shellRect.deflate(2));

    // Internal molded corner screw bosses & structural polycarbonate ribs
    final ribPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.1, w * 0.003);
    canvas.drawLine(
      Offset(w * 0.085, h * 0.04),
      Offset(w * 0.085, h * 0.94),
      ribPaint,
    );
    canvas.drawLine(
      Offset(w * 0.915, h * 0.04),
      Offset(w * 0.915, h * 0.94),
      ribPaint,
    );
    canvas.drawLine(
      Offset(w * 0.04, h * 0.755),
      Offset(w * 0.96, h * 0.755),
      ribPaint,
    );

    // Authentic dark graphite anti-friction slip sheet (signature Sony C60 & clear-shell detail!)
    final slipPath = Path()
      ..moveTo(w * 0.14, h * 0.055)
      ..lineTo(w * 0.86, h * 0.055)
      ..lineTo(w * 0.935, h * 0.18)
      ..lineTo(w * 0.935, h * 0.72)
      ..lineTo(w * 0.82, h * 0.81)
      ..lineTo(w * 0.18, h * 0.81)
      ..lineTo(w * 0.065, h * 0.72)
      ..lineTo(w * 0.065, h * 0.18)
      ..close();

    final isCrystalIce = skin.id == 'crystal_ice_92';
    canvas.drawPath(
      slipPath,
      Paint()
        ..color = isCrystalIce
            ? Colors.white.withValues(alpha: 0.28)
            : const Color(0xFF0E1014).withValues(alpha: 0.62),
    );
    canvas.drawPath(
      slipPath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Full rotating wound magnetic tape spools visible through clear shell
    _drawTapeSpool(canvas, leftCenter, leftTapeR, hubR, isFullVisible: true);
    _drawTapeSpool(canvas, rightCenter, rightTapeR, hubR, isFullVisible: true);

    // Corner nylon guide rollers (left & right bottom corners)
    final leftRoller = Offset(w * 0.115, h * 0.825);
    final rightRoller = Offset(w * 0.885, h * 0.825);
    final rollerR = h * 0.056;

    // Visible continuous magnetic tape path from spools -> corner rollers -> bottom head bridge
    final tapeRibbonPaint = Paint()
      ..color = skin.tapeColor.withValues(alpha: 0.92)
      ..strokeWidth = max(1.8, h * 0.013)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final leftTapeStart = Offset(
      leftCenter.dx - leftTapeR * 0.92,
      leftCenter.dy + leftTapeR * 0.36,
    );
    final rightTapeStart = Offset(
      rightCenter.dx + rightTapeR * 0.92,
      rightCenter.dy + rightTapeR * 0.36,
    );

    final tapePath = Path()
      ..moveTo(leftTapeStart.dx, leftTapeStart.dy)
      ..lineTo(leftRoller.dx - rollerR * 0.72, leftRoller.dy + rollerR * 0.35)
      ..quadraticBezierTo(
        leftRoller.dx,
        leftRoller.dy + rollerR * 1.15,
        w * 0.24,
        h * 0.935,
      )
      ..lineTo(w * 0.76, h * 0.935)
      ..quadraticBezierTo(
        rightRoller.dx,
        rightRoller.dy + rollerR * 1.15,
        rightRoller.dx + rollerR * 0.72,
        rightRoller.dy + rollerR * 0.35,
      )
      ..lineTo(rightTapeStart.dx, rightTapeStart.dy);
    canvas.drawPath(tapePath, tapeRibbonPaint);

    // Draw corner rollers on top of tape routing
    for (final roller in [leftRoller, rightRoller]) {
      canvas.drawCircle(
        roller,
        rollerR,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.3, -0.3),
            colors: isCrystalIce
                ? const [Color(0xFFFFFFFF), Color(0xFFB7C0CC)]
                : const [Color(0xFF454B54), Color(0xFF14171C)],
          ).createShader(Rect.fromCircle(center: roller, radius: rollerR)),
      );
      canvas.drawCircle(
        roller,
        rollerR * 0.45,
        Paint()..color = const Color(0xFF1C2128),
      );
      canvas.drawCircle(
        roller,
        rollerR * 0.20,
        Paint()..color = const Color(0xFFD5DCE6),
      );
    }

    // Subtle frosted polycarbonate reflection sweep across the clear shell
    final clearGlare = Path()
      ..moveTo(w * 0.08, 0)
      ..lineTo(w * 0.28, 0)
      ..lineTo(w * 0.14, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      clearGlare,
      Paint()..color = Colors.white.withValues(alpha: 0.08),
    );

    canvas.restore();
  }

  /// Builds a period-accurate cassette paper label path with 45-degree chamfered upper corners.
  Path _chamferedLabelPath(Rect r, double chamfer, double bottomRadius) {
    return Path()
      ..moveTo(r.left + chamfer, r.top)
      ..lineTo(r.right - chamfer, r.top)
      ..lineTo(r.right, r.top + chamfer)
      ..lineTo(r.right, r.bottom - bottomRadius)
      ..quadraticBezierTo(r.right, r.bottom, r.right - bottomRadius, r.bottom)
      ..lineTo(r.left + bottomRadius, r.bottom)
      ..quadraticBezierTo(r.left, r.bottom, r.left, r.bottom - bottomRadius)
      ..lineTo(r.left, r.top + chamfer)
      ..close();
  }

  void _drawLabel(Canvas canvas, double w, double h) {
    if (skin.labelStyle == CassetteLabelStyle.crystalClear) {
      _drawCrystalClearLabel(canvas, w, h);
      return;
    }

    final labelRect = Rect.fromLTWH(w * 0.068, h * 0.078, w * 0.864, h * 0.648);
    final labelPath = _chamferedLabelPath(labelRect, w * 0.022, w * 0.014);

    // Subtle recessed sticker shadow on shell
    canvas.drawPath(
      labelPath.shift(const Offset(0, 1.4)),
      Paint()..color = Colors.black.withValues(alpha: 0.34),
    );

    canvas.save();
    canvas.clipPath(labelPath);

    // Matte paper base gradient (warm subtle top-to-bottom lighting)
    canvas.drawRect(
      labelRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(skin.labelBackground, Colors.white, 0.05)!,
            skin.labelBackground,
            Color.lerp(skin.labelBackground, Colors.black, 0.05)!,
          ],
        ).createShader(labelRect),
    );

    switch (skin.labelStyle) {
      case CassetteLabelStyle.whiteIndexClassic:
        _drawWhiteIndexClassicBody(canvas, w, h, labelRect);
      case CassetteLabelStyle.maxell86:
        _drawMaxell86Body(canvas, w, h, labelRect);
      case CassetteLabelStyle.retroStripes:
        _drawRetroStripesBody(canvas, w, h, labelRect);
      case CassetteLabelStyle.crystalClear:
        break;
    }

    canvas.restore();

    // Crisp printed paper edge
    canvas.drawPath(
      labelPath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  /// Authentic Sony Low-Noise C60 / TDK D90 / Sony HF-S paper label style (Ref Image 2).
  void _drawWhiteIndexClassicBody(
    Canvas canvas,
    double w,
    double h,
    Rect labelRect,
  ) {
    // Crisp white/cream upper writing area
    final indexZone = Rect.fromLTWH(
      labelRect.left,
      labelRect.top,
      labelRect.width,
      h * 0.285,
    );
    canvas.drawRect(indexZone, Paint()..color = skin.indexPaperColor);

    // Side edge vertical red/accent tabs (iconic Sony C60 side stripes!)
    final sideTabW = w * 0.022;
    canvas.drawRect(
      Rect.fromLTWH(labelRect.left, h * 0.35, sideTabW, h * 0.38),
      Paint()..color = skin.labelAccent,
    );
    canvas.drawRect(
      Rect.fromLTWH(labelRect.right - sideTabW, h * 0.35, sideTabW, h * 0.38),
      Paint()..color = skin.labelAccent,
    );

    // Iconic dual-square Side Badge on upper-left (like Sony C60 Image 2!)
    final badgeLeft = w * 0.095;
    final badgeTop = h * 0.118;
    final sqSize = h * 0.132;
    // Left black reel square
    canvas.drawRect(
      Rect.fromLTWH(badgeLeft, badgeTop, sqSize, sqSize),
      Paint()..color = skin.labelSecondaryAccent,
    );
    canvas.drawCircle(
      Offset(badgeLeft + sqSize * 0.5, badgeTop + sqSize * 0.5),
      sqSize * 0.34,
      Paint()..color = skin.indexPaperColor,
    );
    // Right accent square with Side A / B
    final sideSq = Rect.fromLTWH(badgeLeft + sqSize + 2.5, badgeTop, sqSize, sqSize);
    canvas.drawRect(sideSq, Paint()..color = skin.labelAccent);
    canvas.drawCircle(
      sideSq.center,
      sqSize * 0.38,
      Paint()..color = skin.indexPaperColor,
    );
    _paintText(
      canvas,
      isSideB ? 'B' : 'A',
      Offset(sideSq.left, sideSq.top + sqSize * 0.13),
      sqSize,
      TextStyle(
        color: skin.labelSecondaryAccent,
        fontWeight: FontWeight.w900,
        fontSize: sqSize * 0.68,
      ),
      align: TextAlign.center,
    );

    // Ruled handwritten INDEX writing section on upper-right
    final writeLeft = badgeLeft + sqSize * 2 + w * 0.025;
    final writeRight = w * 0.905;
    _drawHandwrittenIndexBlock(
      canvas,
      w: w,
      h: h,
      left: writeLeft,
      top: h * 0.102,
      right: writeRight,
      bottom: h * 0.348,
      showIndexCaption: true,
    );

    // Optional Noise Reduction micro-checkboxes on right flank of window
    if (skin.showNoiseReductionBoxes && w >= 200) {
      _drawNoiseReductionBoxes(
        canvas,
        w,
        h,
        Offset(w * 0.818, h * 0.425),
        skin.labelText,
      );
    }

    // Bottom classic bold colored bar + Sony/brand typography + arrow + type badge
    final bottomBarY = h * 0.605;
    canvas.drawRect(
      Rect.fromLTWH(
        labelRect.left,
        labelRect.bottom - h * 0.028,
        labelRect.width,
        h * 0.028,
      ),
      Paint()..color = skin.labelAccent,
    );

    // Bold Brand header (bottom-left like SONY in Image 2)
    _paintText(
      canvas,
      isStream ? 'FM · ${skin.brandHeader}' : skin.brandHeader,
      Offset(w * 0.112, bottomBarY + h * 0.004),
      w * 0.34,
      TextStyle(
        color: skin.labelSecondaryAccent,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.072,
        letterSpacing: 1.4,
      ),
    );

    // Iconic red directional play arrow badge in center-bottom (Ref Image 2!)
    final arrowBox = Rect.fromLTWH(w * 0.455, bottomBarY + h * 0.004, w * 0.078, h * 0.095);
    canvas.drawRect(arrowBox, Paint()..color = skin.labelAccent);
    final arrowPath = Path()
      ..moveTo(arrowBox.left + arrowBox.width * 0.22, arrowBox.center.dy - arrowBox.height * 0.16)
      ..lineTo(arrowBox.left + arrowBox.width * 0.56, arrowBox.center.dy - arrowBox.height * 0.16)
      ..lineTo(arrowBox.left + arrowBox.width * 0.56, arrowBox.center.dy - arrowBox.height * 0.34)
      ..lineTo(arrowBox.left + arrowBox.width * 0.84, arrowBox.center.dy)
      ..lineTo(arrowBox.left + arrowBox.width * 0.56, arrowBox.center.dy + arrowBox.height * 0.34)
      ..lineTo(arrowBox.left + arrowBox.width * 0.56, arrowBox.center.dy + arrowBox.height * 0.16)
      ..lineTo(arrowBox.left + arrowBox.width * 0.22, arrowBox.center.dy + arrowBox.height * 0.16)
      ..close();
    canvas.drawPath(arrowPath, Paint()..color = skin.indexPaperColor);

    // Technical bias & origin stamp right of arrow
    _paintText(
      canvas,
      skin.biasText.split('·').first.trim(),
      Offset(w * 0.545, bottomBarY + h * 0.008),
      w * 0.22,
      TextStyle(
        color: skin.labelSecondaryAccent,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.038,
        letterSpacing: 0.4,
      ),
    );
    _paintText(
      canvas,
      'Compact Cassette · ${skin.originStamp}',
      Offset(w * 0.545, bottomBarY + h * 0.052),
      w * 0.22,
      TextStyle(
        color: skin.labelSecondaryAccent.withValues(alpha: 0.72),
        fontWeight: FontWeight.w700,
        fontSize: h * 0.028,
        fontStyle: FontStyle.italic,
      ),
    );

    // Large vintage tape length badge on bottom-right (C60 / D90 / HF-S 90)
    _paintText(
      canvas,
      skin.typeBadge,
      Offset(w * 0.74, bottomBarY - h * 0.002),
      w * 0.165,
      TextStyle(
        color: skin.labelAccent,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.078,
        letterSpacing: 0.4,
      ),
      align: TextAlign.right,
    );
  }

  /// Authentic 1986 Maxell Epitaxial / XLII / MX metallic-foil design with inset white INDEX card.
  void _drawMaxell86Body(
    Canvas canvas,
    double w,
    double h,
    Rect labelRect,
  ) {
    // Top metallic foil brand band
    final topBandH = h * 0.076;
    canvas.drawRect(
      Rect.fromLTWH(labelRect.left, labelRect.top, labelRect.width, topBandH),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            skin.labelAccent,
            Color.lerp(skin.labelAccent, Colors.white, 0.22)!,
            skin.labelAccent,
          ],
        ).createShader(
          Rect.fromLTWH(labelRect.left, labelRect.top, labelRect.width, topBandH),
        ),
    );

    // Signature 1986 Maxell parallel racing pinstripes
    canvas.drawRect(
      Rect.fromLTWH(
        labelRect.left,
        labelRect.top + topBandH,
        labelRect.width,
        h * 0.013,
      ),
      Paint()..color = skin.labelSecondaryAccent,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        labelRect.left,
        labelRect.top + topBandH + h * 0.019,
        labelRect.width,
        h * 0.007,
      ),
      Paint()..color = skin.labelAccent.withValues(alpha: 0.78),
    );

    // Brand header & type badge in top foil band
    _paintText(
      canvas,
      isStream ? 'LIVE FM · ${skin.brandHeader}' : skin.brandHeader,
      Offset(w * 0.10, labelRect.top + h * 0.015),
      w * 0.56,
      TextStyle(
        color: Colors.white.withValues(alpha: 0.97),
        fontWeight: FontWeight.w900,
        fontSize: h * 0.041,
        letterSpacing: 1.2,
      ),
    );
    _paintText(
      canvas,
      skin.typeBadge,
      Offset(w * 0.67, labelRect.top + h * 0.011),
      w * 0.23,
      TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.049,
        letterSpacing: 0.9,
      ),
      align: TextAlign.right,
    );

    // Dedicated white/ivory ruled INDEX writing card inset cleanly above the window
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.092, h * 0.186, w * 0.816, h * 0.164),
      Radius.circular(w * 0.010),
    );
    canvas.drawRRect(
      cardRect,
      Paint()..color = skin.indexPaperColor,
    );
    canvas.drawRRect(
      cardRect,
      Paint()
        ..color = skin.labelAccent.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Side badge (A / B) tucked on the left edge of the white INDEX card
    final sideBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.102, h * 0.202, w * 0.068, h * 0.132),
      Radius.circular(w * 0.008),
    );
    canvas.drawRRect(sideBox, Paint()..color = skin.labelAccent);
    _paintText(
      canvas,
      isSideB ? 'B' : 'A',
      Offset(w * 0.102, h * 0.214),
      w * 0.068,
      TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.072,
      ),
      align: TextAlign.center,
    );

    // Handwritten song title & artist inside the white ruled INDEX card
    _drawHandwrittenIndexBlock(
      canvas,
      w: w,
      h: h,
      left: w * 0.185,
      top: h * 0.192,
      right: w * 0.892,
      bottom: h * 0.344,
      showIndexCaption: false,
    );

    // Bottom metallic bias bar
    canvas.drawRect(
      Rect.fromLTWH(labelRect.left, h * 0.652, labelRect.width, h * 0.076),
      Paint()..color = skin.labelSecondaryAccent.withValues(alpha: 0.92),
    );
    _paintText(
      canvas,
      '${skin.biasText} · ${skin.durationCode}',
      Offset(w * 0.10, h * 0.668),
      w * 0.80,
      TextStyle(
        color: Colors.white.withValues(alpha: 0.94),
        fontWeight: FontWeight.w800,
        fontSize: h * 0.033,
        letterSpacing: 0.95,
      ),
      align: TextAlign.center,
    );
  }

  /// Vintage 70s/80s colorful paper label with white ruled INDEX strip & optional diagonal racing stripes.
  void _drawRetroStripesBody(
    Canvas canvas,
    double w,
    double h,
    Rect labelRect,
  ) {
    // Upper crisp white/cream ruled INDEX writing zone (full width)
    final paperTop = Rect.fromLTWH(
      labelRect.left,
      labelRect.top,
      labelRect.width,
      h * 0.242,
    );
    canvas.drawRect(paperTop, Paint()..color = skin.indexPaperColor);

    // Thin decorative top color hairline
    canvas.drawRect(
      Rect.fromLTWH(labelRect.left, labelRect.top, labelRect.width, h * 0.018),
      Paint()..color = skin.labelAccent,
    );

    // Handwritten song title & artist inside the white INDEX strip
    _drawHandwrittenIndexBlock(
      canvas,
      w: w,
      h: h,
      left: w * 0.105,
      top: h * 0.104,
      right: w * 0.895,
      bottom: h * 0.312,
      showIndexCaption: true,
    );

    // Center colored band around viewing window
    canvas.drawRect(
      Rect.fromLTWH(labelRect.left, h * 0.320, labelRect.width, h * 0.302),
      Paint()..color = skin.labelBackground,
    );

    // Iconic diagonal 3-color racing stripes (Reference Image 1 Studio Olive!)
    if (skin.hasDiagonalStripes) {
      final stripeColors = [
        skin.labelAccent,
        const Color(0xFFF3EFE6),
        skin.labelSecondaryAccent,
      ];
      for (int i = 0; i < stripeColors.length; i++) {
        final baseX = w * (0.715 + i * 0.056);
        final stripe = Path()
          ..moveTo(baseX, h * 0.320)
          ..lineTo(baseX + w * 0.044, h * 0.320)
          ..lineTo(baseX - w * 0.055, h * 0.726)
          ..lineTo(baseX - w * 0.099, h * 0.726)
          ..close();
        canvas.drawPath(stripe, Paint()..color = stripeColors[i]);
      }
    } else {
      // Classic horizontal accent stripe beneath window (BASF / Orange 90 style)
      canvas.drawRect(
        Rect.fromLTWH(labelRect.left, h * 0.592, labelRect.width, h * 0.032),
        Paint()..color = skin.labelAccent,
      );
    }

    // Left flank Side Badge (A / SIDE)
    _paintText(
      canvas,
      isSideB ? 'B' : 'A',
      Offset(w * 0.085, h * 0.415),
      w * 0.10,
      TextStyle(
        color: skin.labelText,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.092,
      ),
      align: TextAlign.center,
    );
    _paintText(
      canvas,
      'SIDE',
      Offset(w * 0.085, h * 0.515),
      w * 0.10,
      TextStyle(
        color: skin.labelText.withValues(alpha: 0.8),
        fontWeight: FontWeight.w800,
        fontSize: h * 0.034,
        letterSpacing: 0.7,
      ),
      align: TextAlign.center,
    );

    // Right flank Noise Reduction IN/OUT micro-checkboxes
    if (skin.showNoiseReductionBoxes && !skin.hasDiagonalStripes && w >= 200) {
      _drawNoiseReductionBoxes(
        canvas,
        w,
        h,
        Offset(w * 0.818, h * 0.425),
        skin.labelText,
      );
    }

    // Bottom colored footer bar
    canvas.drawRect(
      Rect.fromLTWH(labelRect.left, h * 0.624, labelRect.width, h * 0.104),
      Paint()..color = skin.labelSecondaryAccent,
    );

    _paintText(
      canvas,
      isStream ? 'LIVE FM · ${skin.brandHeader}' : skin.brandHeader,
      Offset(w * 0.102, h * 0.648),
      w * 0.48,
      TextStyle(
        color: Colors.white.withValues(alpha: 0.96),
        fontWeight: FontWeight.w900,
        fontSize: h * 0.048,
        letterSpacing: 1.0,
      ),
    );
    _paintText(
      canvas,
      '${skin.durationCode}  ${skin.typeBadge}',
      Offset(w * 0.58, h * 0.642),
      w * 0.315,
      TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.056,
        letterSpacing: 0.6,
      ),
      align: TextAlign.right,
    );
  }

  /// Sleek crystal-clear transparent cassette label (Ref Image 1 row 2 & 4 clear shells):
  /// leaves upper polycarbonate open to admire the spinning spools and places a crisp
  /// white ruled INDEX strip right below the reels for handwritten song titles!
  void _drawCrystalClearLabel(Canvas canvas, double w, double h) {
    final isIce = skin.id == 'crystal_ice_92';
    final silkColor =
        isIce ? const Color(0xFF1F2733) : Colors.white.withValues(alpha: 0.88);

    // Silkscreened brand print on upper transparent shell
    _paintText(
      canvas,
      isStream ? 'LIVE FM · ${skin.brandHeader}' : skin.brandHeader,
      Offset(w * 0.10, h * 0.088),
      w * 0.58,
      TextStyle(
        color: silkColor,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.044,
        letterSpacing: 1.4,
      ),
    );
    _paintText(
      canvas,
      '${skin.durationCode} · ${skin.typeBadge}',
      Offset(w * 0.66, h * 0.088),
      w * 0.24,
      TextStyle(
        color: silkColor,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.042,
        letterSpacing: 0.8,
      ),
      align: TextAlign.right,
    );

    // Crisp white paper INDEX writing strip across lower-middle zone (Ref Image 1 clear cassette!)
    final stripRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.085, h * 0.592, w * 0.83, h * 0.148),
      Radius.circular(w * 0.012),
    );
    canvas.drawRRect(
      stripRect.shift(const Offset(0, 1.2)),
      Paint()..color = Colors.black.withValues(alpha: 0.28),
    );
    canvas.drawRRect(
      stripRect,
      Paint()..color = skin.indexPaperColor,
    );
    canvas.drawRRect(
      stripRect,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    // Side badge on left of white strip
    final sideBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.098, h * 0.608, w * 0.068, h * 0.116),
      Radius.circular(w * 0.008),
    );
    canvas.drawRRect(sideBox, Paint()..color = skin.labelAccent);
    _paintText(
      canvas,
      isSideB ? 'B' : 'A',
      Offset(w * 0.098, h * 0.618),
      w * 0.068,
      TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        fontSize: h * 0.066,
      ),
      align: TextAlign.center,
    );

    // Handwritten ballpoint-pen song title & artist on the white INDEX strip
    _drawHandwrittenIndexBlock(
      canvas,
      w: w,
      h: h,
      left: w * 0.182,
      top: h * 0.598,
      right: w * 0.900,
      bottom: h * 0.734,
      showIndexCaption: false,
    );
  }

  /// Draws the classic white paper ruled lines + handwritten ballpoint-pen song title & artist!
  void _drawHandwrittenIndexBlock(
    Canvas canvas, {
    required double w,
    required double h,
    required double left,
    required double top,
    required double right,
    required double bottom,
    required bool showIndexCaption,
  }) {
    final zoneW = right - left;
    final zoneH = bottom - top;

    // Tiny printed "INDEX" label at upper-left (classic Sony/TDK/BASF detail)
    if (showIndexCaption && w >= 165) {
      _paintText(
        canvas,
        'INDEX',
        Offset(left, top + zoneH * 0.02),
        zoneW * 0.30,
        TextStyle(
          color: skin.ruledLineColor.withValues(alpha: 0.85),
          fontWeight: FontWeight.w800,
          fontSize: max(6.5, h * 0.026),
          letterSpacing: 1.0,
        ),
      );
    }

    // Two thin authentic ruled writing lines
    final line1Y = top + zoneH * 0.54;
    final line2Y = top + zoneH * 0.90;
    final rulePaint = Paint()
      ..color = skin.ruledLineColor
      ..strokeWidth = max(0.75, h * 0.003);

    canvas.drawLine(Offset(left, line1Y), Offset(right, line1Y), rulePaint);
    canvas.drawLine(Offset(left, line2Y), Offset(right, line2Y), rulePaint);

    final displayTitle = title.trim().isEmpty ? 'RetroTape Mix \'86' : title.trim();
    final displaySub = subtitle.trim().isEmpty
        ? (isSideB ? 'Lado B · Stereo' : 'Lado A · Stereo')
        : subtitle.trim();

    // Organic slight hand-written pen slant (-0.65 degrees) sitting right on the ruled lines
    canvas.save();
    canvas.translate(left + zoneW * 0.02, top + zoneH * 0.08);
    canvas.rotate(-0.011);

    // Subtle pen ink bleed shadow + crisp ballpoint pen stroke
    final titleFontSize = (zoneH * 0.44).clamp(9.0, h * 0.095);
    final subFontSize = (zoneH * 0.31).clamp(7.5, h * 0.068);

    _paintText(
      canvas,
      displayTitle,
      Offset(0, zoneH * 0.02),
      zoneW * 0.96,
      TextStyle(
        color: skin.inkColor,
        fontFamily: 'CassetteHand',
        fontWeight: FontWeight.w700,
        fontSize: titleFontSize,
        height: 1.02,
      ),
      maxLines: 1,
    );

    _paintText(
      canvas,
      displaySub,
      Offset(zoneW * 0.015, zoneH * 0.46),
      zoneW * 0.94,
      TextStyle(
        color: skin.inkColor.withValues(alpha: 0.80),
        fontFamily: 'CassetteHand',
        fontWeight: FontWeight.w400,
        fontSize: subFontSize,
        height: 1.04,
      ),
      maxLines: 1,
    );

    canvas.restore();
  }

  /// Draws authentic tiny "NOISE REDUCTION  [ ] IN  [ ] OUT" checkboxes (Ref Image 1).
  void _drawNoiseReductionBoxes(
    Canvas canvas,
    double w,
    double h,
    Offset origin,
    Color textColor,
  ) {
    final style = TextStyle(
      color: textColor.withValues(alpha: 0.78),
      fontWeight: FontWeight.w800,
      fontSize: max(5.5, h * 0.022),
      letterSpacing: 0.3,
    );
    _paintText(canvas, 'NOISE', origin, w * 0.11, style);
    _paintText(
      canvas,
      'REDUCTION',
      Offset(origin.dx, origin.dy + h * 0.024),
      w * 0.11,
      style,
    );

    final boxSize = h * 0.026;
    final boxBorder = Paint()
      ..color = textColor.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final boxFill = Paint()..color = skin.indexPaperColor;

    // IN checkbox (checked with subtle ink X when metallic/CrO2 or Dolby)
    final inRect = Rect.fromLTWH(origin.dx, origin.dy + h * 0.056, boxSize, boxSize);
    canvas.drawRect(inRect, boxFill);
    canvas.drawRect(inRect, boxBorder);
    _paintText(
      canvas,
      'IN',
      Offset(inRect.right + 3, inRect.top - 0.5),
      w * 0.06,
      style,
    );

    final outRect = Rect.fromLTWH(origin.dx, origin.dy + h * 0.092, boxSize, boxSize);
    canvas.drawRect(outRect, boxFill);
    canvas.drawRect(outRect, boxBorder);
    _paintText(
      canvas,
      'OUT',
      Offset(outRect.right + 3, outRect.top - 0.5),
      w * 0.06,
      style,
    );
  }

  /// For crystal-clear shells, draws the two 3D rotating hubs + crisp center tape scale
  /// directly inside the open transparent shell without hiding the full visible tape packs.
  void _drawClearWindowOverlay(
    Canvas canvas,
    double w,
    double h,
    Offset leftCenter,
    Offset rightCenter,
    double leftTapeR,
    double rightTapeR,
    double hubR,
  ) {
    // Center precision gauge scale printed on the clear acrylic between hubs
    final isIce = skin.id == 'crystal_ice_92';
    final tickColor = isIce
        ? const Color(0xFF1F2733).withValues(alpha: 0.62)
        : Colors.white.withValues(alpha: 0.68);
    _drawWindowScaleTicks(canvas, w, h, tickColor, drawBackingPlate: false);

    // 3D rotating reel hubs
    _drawHub(canvas, leftCenter, hubR, _effectiveLeftAngle);
    _drawHub(canvas, rightCenter, hubR, _effectiveRightAngle);

    // Outer hub clear-plastic guide rings
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(leftCenter, hubR * 1.15, ringPaint);
    canvas.drawCircle(rightCenter, hubR * 1.15, ringPaint);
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
          Rect.fromLTWH(w * 0.165, h * 0.372, w * 0.67, h * 0.248),
          Rect.fromLTWH(w * 0.180, h * 0.386, w * 0.64, h * 0.220),
          h * 0.055,
          h * 0.044,
        ),
      CassetteWindowStyle.vintageRect => (
          Rect.fromLTWH(w * 0.205, h * 0.382, w * 0.59, h * 0.228),
          Rect.fromLTWH(w * 0.220, h * 0.396, w * 0.56, h * 0.200),
          h * 0.026,
          h * 0.018,
        ),
      CassetteWindowStyle.classicOval => (
          Rect.fromLTWH(w * 0.195, h * 0.374, w * 0.61, h * 0.244),
          Rect.fromLTWH(w * 0.210, h * 0.388, w * 0.58, h * 0.216),
          h * 0.122,
          h * 0.108,
        ),
    };

    // Deep recessed black molded window bezel
    final windowOuter = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(outerRadius),
    );
    canvas.drawRRect(
      windowOuter,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0A0B0E), Color(0xFF23262E)],
        ).createShader(outerRect),
    );
    canvas.drawRRect(
      windowOuter,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    final cavity = RRect.fromRectAndRadius(
      innerRect,
      Radius.circular(innerRadius),
    );

    canvas.save();
    canvas.clipRRect(cavity);

    // Dark recessed interior behind window
    canvas.drawRRect(cavity, Paint()..color = skin.windowBackground);

    // Iconic white/ivory light-catching backing plate in the center window
    // (exactly like Sony C60 Image 2 & BASF LH '84 — makes tape silhouettes pop!)
    final gaugePlate = Rect.fromLTWH(w * 0.405, innerRect.top + 2, w * 0.19, innerRect.height - 4);
    canvas.drawRect(
      gaugePlate,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFD8D7D0),
            Color(0xFFF3F2EC),
            Color(0xFFC8C7BF),
          ],
        ).createShader(gaugePlate),
    );

    // Left and right wound magnetic tape packs (overlapping onto the white center plate!)
    _drawTapeSpool(canvas, leftCenter, leftTapeR, hubR, isFullVisible: false);
    _drawTapeSpool(canvas, rightCenter, rightTapeR, hubR, isFullVisible: false);

    // Center recessed glass gauge box + 100 · 50 · 0 scale ticks (Ref Image 2!)
    _drawWindowScaleTicks(
      canvas,
      w,
      h,
      const Color(0xFFEAECE8),
      drawBackingPlate: true,
    );

    // 3D Rotating 6-spline cassette hubs
    _drawHub(canvas, leftCenter, hubR, _effectiveLeftAngle);
    _drawHub(canvas, rightCenter, hubR, _effectiveRightAngle);

    // Top inner bezel drop shadow inside the glass
    canvas.drawRect(
      Rect.fromLTWH(innerRect.left, innerRect.top, innerRect.width, h * 0.028),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.55),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromLTWH(innerRect.left, innerRect.top, innerRect.width, h * 0.028),
        ),
    );

    // Glossy diagonal acrylic glass reflections
    final glare1 = Path()
      ..moveTo(w * 0.25, innerRect.top)
      ..lineTo(w * 0.39, innerRect.top)
      ..lineTo(w * 0.28, innerRect.bottom)
      ..lineTo(w * 0.17, innerRect.bottom)
      ..close();
    canvas.drawPath(
      glare1,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );

    final glare2 = Path()
      ..moveTo(w * 0.55, innerRect.top)
      ..lineTo(w * 0.61, innerRect.top)
      ..lineTo(w * 0.50, innerRect.bottom)
      ..lineTo(w * 0.44, innerRect.bottom)
      ..close();
    canvas.drawPath(
      glare2,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );

    canvas.restore();
  }

  void _drawWindowScaleTicks(
    Canvas canvas,
    double w,
    double h,
    Color tickColor, {
    required bool drawBackingPlate,
  }) {
    if (drawBackingPlate) {
      final centerBox = Rect.fromLTWH(w * 0.405, h * 0.405, w * 0.19, h * 0.180);
      canvas.drawRect(
        centerBox,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      // Translucent smoked strip behind the numbers so 100 / 50 / 0 are always readable
      canvas.drawRect(
        Rect.fromLTWH(w * 0.408, h * 0.505, w * 0.184, h * 0.072),
        Paint()..color = Colors.black.withValues(alpha: 0.52),
      );
    }

    final tickPaint = Paint()
      ..color = tickColor.withValues(alpha: 0.82)
      ..strokeWidth = max(0.9, w * 0.0024);

    for (int i = 0; i <= 10; i++) {
      final x = w * 0.418 + (w * 0.164) * (i / 10.0);
      final isMajor = i == 0 || i == 5 || i == 10;
      canvas.drawLine(
        Offset(x, h * 0.512),
        Offset(x, h * (isMajor ? 0.476 : 0.492)),
        tickPaint,
      );
    }

    if (w >= 170) {
      final numStyle = TextStyle(
        color: tickColor.withValues(alpha: 0.90),
        fontSize: max(6.5, h * 0.032),
        fontWeight: FontWeight.w800,
        fontFamily: 'monospace',
      );
      _paintText(canvas, '100', Offset(w * 0.412, h * 0.524), w * 0.06, numStyle);
      _paintText(
        canvas,
        '50',
        Offset(w * 0.470, h * 0.524),
        w * 0.06,
        numStyle,
        align: TextAlign.center,
      );
      _paintText(
        canvas,
        '0',
        Offset(w * 0.530, h * 0.524),
        w * 0.055,
        numStyle,
        align: TextAlign.right,
      );
    }
  }

  /// Draws realistic wound magnetic Mylar tape pack with concentric layer rings & anisotropic sheen.
  void _drawTapeSpool(
    Canvas canvas,
    Offset center,
    double outerRadius,
    double hubRadius, {
    required bool isFullVisible,
  }) {
    // Base magnetic tape radial shading (slightly lighter ferric tone toward edge)
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(skin.tapeColor, Colors.black, 0.25)!,
            skin.tapeColor,
            Color.lerp(skin.tapeColor, const Color(0xFF7A4A30), 0.14)!,
            Color.lerp(skin.tapeColor, Colors.black, 0.35)!,
          ],
          stops: const [0.35, 0.65, 0.92, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: outerRadius)),
    );

    // Anisotropic gloss reflection across the wound magnetic tape pack
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: center, radius: outerRadius)),
    );
    final sheenPaint = Paint()
      ..color = Colors.white.withValues(alpha: isFullVisible ? 0.09 : 0.07);
    final wedge1 = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(center.dx - outerRadius * 0.85, center.dy - outerRadius)
      ..lineTo(center.dx - outerRadius * 0.20, center.dy - outerRadius)
      ..close();
    final wedge2 = Path()
      ..moveTo(center.dx, center.dy)
      ..lineTo(center.dx + outerRadius * 0.85, center.dy + outerRadius)
      ..lineTo(center.dx + outerRadius * 0.20, center.dy + outerRadius)
      ..close();
    canvas.drawPath(wedge1, sheenPaint);
    canvas.drawPath(wedge2, sheenPaint);
    canvas.restore();

    // Fine concentric wound-tape rings
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.065)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (double r = hubRadius + 3.2; r < outerRadius - 1.5; r += 3.8) {
      canvas.drawCircle(center, r, ringPaint);
    }

    // Crisp outer edge shadow of tape pack
    canvas.drawCircle(
      center,
      outerRadius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.50)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  /// Draws an authentic 3D molded cassette hub with outer flange bevel,
  /// 3 spoke cutouts, leader-tape locking clip, and 6 drive spline teeth!
  void _drawHub(Canvas canvas, Offset center, double radius, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);

    // Subtle ambient occlusion shadow behind hub
    canvas.drawCircle(
      const Offset(0, 1.2),
      radius * 1.03,
      Paint()..color = Colors.black.withValues(alpha: 0.45),
    );

    canvas.rotate(angle);

    // Outer molded nylon/gold hub flange with 3D lighting
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.28, -0.28),
          colors: [
            Color.lerp(skin.hubColor, Colors.white, 0.30)!,
            skin.hubColor,
            Color.lerp(skin.hubColor, Colors.black, 0.22)!,
          ],
          stops: const [0.0, 0.70, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );

    // Molded concentric hub recess groove
    canvas.drawCircle(
      Offset.zero,
      radius * 0.82,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.09,
    );

    // 3 authentic curved spoke cutouts / molded windows around the hub flange (clearly shows spin!)
    final spokePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.14
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final startA = i * (pi * 2 / 3) + 0.25;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius * 0.82),
        startA,
        0.58,
        false,
        spokePaint,
      );
    }

    // Authentic tiny leader-tape locking clip notch on the hub rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(radius * 0.88, 0),
          width: radius * 0.24,
          height: radius * 0.14,
        ),
        Radius.circular(radius * 0.04),
      ),
      Paint()..color = skin.labelAccent,
    );

    // Deep hollow capstan spindle bore
    canvas.drawCircle(
      Offset.zero,
      radius * 0.64,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(skin.hubTeethColor, Colors.black, 0.35)!,
            skin.hubTeethColor,
          ],
        ).createShader(
          Rect.fromCircle(center: Offset.zero, radius: radius * 0.64),
        ),
    );

    // 6 precision drive spline teeth pointing inward into the hollow bore
    final toothPaint = Paint()..color = skin.hubColor;
    final toothShadow = Paint()..color = Colors.black.withValues(alpha: 0.28);
    for (int i = 0; i < 6; i++) {
      final a = (pi * 2 / 6) * i;
      canvas.save();
      canvas.rotate(a);
      final toothRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(radius * 0.54, 0),
          width: radius * 0.28,
          height: radius * 0.17,
        ),
        Radius.circular(radius * 0.04),
      );
      canvas.drawRRect(toothRect.shift(const Offset(0.5, 0.8)), toothShadow);
      canvas.drawRRect(toothRect, toothPaint);
      canvas.restore();
    }

    // Inner bright bevel rim around hub perimeter
    canvas.drawCircle(
      Offset.zero,
      radius * 0.98,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );

    canvas.restore();
  }

  /// Draws the raised 3D bottom trapezoid head-bridge, capstan drive holes,
  /// alignment slots, exposed magnetic tape strip, and copper/felt pressure pad!
  void _drawBottomBridge(Canvas canvas, double w, double h) {
    final bridgePath = Path()
      ..moveTo(w * 0.165, h)
      ..lineTo(w * 0.220, h * 0.758)
      ..lineTo(w * 0.780, h * 0.758)
      ..lineTo(w * 0.835, h)
      ..close();

    // Subtle drop shadow above the raised trapezoid edge
    canvas.drawPath(
      bridgePath.shift(const Offset(0, -1.6)),
      Paint()..color = Colors.black.withValues(alpha: 0.32),
    );

    // Raised 3D trapezoid fill (frosted translucent on clear shells, solid molded on opaque)
    canvas.drawPath(
      bridgePath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: skin.isTranslucent
              ? [
                  Colors.white.withValues(alpha: 0.34),
                  skin.shellPrimary.withValues(alpha: 0.62),
                  skin.shellSecondary.withValues(alpha: 0.76),
                ]
              : [
                  Color.lerp(skin.shellPrimary, Colors.white, 0.12)!,
                  skin.shellPrimary,
                  skin.shellSecondary,
                ],
        ).createShader(Rect.fromLTWH(w * 0.165, h * 0.758, w * 0.67, h * 0.242)),
    );

    // Molded bevel border on trapezoid
    canvas.drawPath(
      bridgePath,
      Paint()
        ..color = skin.isTranslucent
            ? Colors.white.withValues(alpha: 0.45)
            : skin.shellBorder.withValues(alpha: 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Subtle molded top specular crease along trapezoid top edge
    canvas.drawLine(
      Offset(w * 0.225, h * 0.764),
      Offset(w * 0.775, h * 0.764),
      Paint()
        ..color = Colors.white.withValues(alpha: skin.isTranslucent ? 0.50 : 0.16)
        ..strokeWidth = 1.1,
    );

    // Center head-access cutout with copper spring leaf, beige felt pressure pad & exposed tape!
    final headBay = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.405, h * 0.918, w * 0.19, h * 0.082),
      const Radius.circular(3),
    );
    canvas.drawRRect(headBay, Paint()..color = const Color(0xFF0A0B0E));

    // Copper pressure-pad spring leaf inside head bay
    canvas.drawRect(
      Rect.fromLTWH(w * 0.425, h * 0.932, w * 0.15, h * 0.014),
      Paint()..color = const Color(0xFFB88346),
    );
    // Tiny classic beige felt pressure pad right behind the tape
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.472, h * 0.938, w * 0.056, h * 0.028),
        const Radius.circular(1.5),
      ),
      Paint()..color = const Color(0xFFD6C7A9),
    );
    // Exposed dark magnetic tape strip stretched cleanly across bottom head opening
    canvas.drawRect(
      Rect.fromLTWH(w * 0.34, h * 0.962, w * 0.32, h * 0.032),
      Paint()..color = skin.tapeColor,
    );
    // Subtle sheen on exposed tape ribbon
    canvas.drawLine(
      Offset(w * 0.34, h * 0.968),
      Offset(w * 0.66, h * 0.968),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.16)
        ..strokeWidth = 0.8,
    );

    // 4 Authentic bottom alignment holes (2 round outer capstan holes + 2 inner guide slots)
    final holeRim = Paint()
      ..color = Colors.white.withValues(alpha: skin.isTranslucent ? 0.42 : 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final pt in [
      Offset(w * 0.275, h * 0.882),
      Offset(w * 0.725, h * 0.882),
    ]) {
      final r = h * 0.045;
      canvas.drawCircle(
        pt,
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(0.25, 0.25),
            colors: [Color(0xFF1A1D24), Color(0xFF060709)],
          ).createShader(Rect.fromCircle(center: pt, radius: r)),
      );
      canvas.drawCircle(pt, r, holeRim);
    }

    for (final cx in [w * 0.375, w * 0.625]) {
      final slot = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.892),
          width: w * 0.034,
          height: h * 0.062,
        ),
        const Radius.circular(3.5),
      );
      canvas.drawRRect(slot, Paint()..color = const Color(0xFF090A0D));
      canvas.drawRRect(slot, holeRim);
    }
  }

  /// Draws a realistic metallic Phillips-head screw set inside a recessed counterbore.
  void _drawScrew(Canvas canvas, Offset center, double radius, double angle) {
    // Molded counterbore recess
    canvas.drawCircle(
      center,
      radius * 1.32,
      Paint()..color = Colors.black.withValues(alpha: 0.42),
    );
    canvas.drawCircle(
      center,
      radius * 1.32,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Metallic domed screw head
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [
            Color.lerp(skin.screwColor, Colors.white, 0.45)!,
            skin.screwColor,
            Color.lerp(skin.screwColor, Colors.black, 0.45)!,
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Rotated Phillips cross-slot
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final slotPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.72)
      ..strokeWidth = max(1.0, radius * 0.25)
      ..strokeCap = StrokeCap.round;
    final half = radius * 0.60;
    canvas.drawLine(Offset(-half, 0), Offset(half, 0), slotPaint);
    canvas.drawLine(Offset(0, -half), Offset(0, half), slotPaint);
    canvas.restore();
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
        '$text|${maxWidth.round()}|${style.fontSize?.toStringAsFixed(1)}|${style.color?.toARGB32()}|${style.fontWeight?.index}|${style.fontFamily}|${style.fontStyle?.index}|${align.index}|$maxLines';
    var tp = _textCache[key];
    if (tp == null) {
      if (_textCache.length >= 120) {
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
