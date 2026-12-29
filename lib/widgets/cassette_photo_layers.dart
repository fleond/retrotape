import 'dart:math';
import 'package:flutter/material.dart';
import '../models/cassette_skin.dart';

/// Layer 1 (Back): Renders the recessed interior, white center gauge backing plate,
/// physically conserved-area wound magnetic tape spools, and 3D rotating 6-spline
/// hubs precisely aligned behind the punched openings of the studio macro cassette photo.
class CassettePhotoReelsPainter extends CustomPainter {
  final CassetteSkin skin;
  final CassettePhotoSpec spec;
  final double progress;
  final double leftReelAngle;
  final double rightReelAngle;
  final double Function()? progressGetter;
  final double Function()? leftAngleGetter;
  final double Function()? rightAngleGetter;

  const CassettePhotoReelsPainter({
    required this.skin,
    required this.spec,
    required this.progress,
    required this.leftReelAngle,
    required this.rightReelAngle,
    this.progressGetter,
    this.leftAngleGetter,
    this.rightAngleGetter,
    super.repaint,
  });

  double get _p => (progressGetter?.call() ?? progress).clamp(0.0, 1.0);
  double get _la => leftAngleGetter?.call() ?? leftReelAngle;
  double get _ra => rightAngleGetter?.call() ?? rightReelAngle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final leftCenter = Offset(w * spec.leftHubX, h * spec.hubY);
    final rightCenter = Offset(w * spec.rightHubX, h * spec.hubY);
    final holeR = h * spec.hubRadiusFactor;
    final hubR = holeR * 1.09; // Slightly larger than bezel cutout for seamless 3D tuck
    final minTapeR = holeR * 1.24;
    final maxTapeR = h * 0.258;

    final p = _p;
    final leftTapeR = sqrt(
      minTapeR * minTapeR +
          (1.0 - p) * (maxTapeR * maxTapeR - minTapeR * minTapeR),
    );
    final rightTapeR = sqrt(
      minTapeR * minTapeR + p * (maxTapeR * maxTapeR - minTapeR * minTapeR),
    );

    final winRect = Rect.fromLTRB(
      w * spec.windowNorm.left,
      h * spec.windowNorm.top,
      w * spec.windowNorm.right,
      h * spec.windowNorm.bottom,
    );

    // Clip strictly to the internal window+hub bay so nothing ever peeks past the photo edges
    final bayClip = Rect.fromLTRB(w * 0.16, h * 0.30, w * 0.84, h * 0.62);
    canvas.save();
    canvas.clipRect(bayClip);

    // Deep dark recessed cassette interior behind the openings
    canvas.drawRect(bayClip, Paint()..color = skin.windowBackground);

    // Iconic white/ivory light-catching backing plate inside the center tape window
    final plateRect = winRect.inflate(2.0);
    canvas.drawRect(
      plateRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFC4C3BC),
            Color(0xFFEBEAE2),
            Color(0xFFD5D4CC),
            Color(0xFFB5B4AC),
          ],
          stops: [0.0, 0.32, 0.72, 1.0],
        ).createShader(plateRect),
    );

    // Wound magnetic tape spools (conserved area physics visible across the center window!)
    _drawTapeSpool(canvas, leftCenter, leftTapeR, holeR);
    _drawTapeSpool(canvas, rightCenter, rightTapeR, holeR);

    // 3D Rotating 6-spline cassette hubs centered inside the left & right circular cutouts
    _drawHub(canvas, leftCenter, hubR, _la);
    _drawHub(canvas, rightCenter, hubR, _ra);

    // Subtle inset rim shadows inside the two circular hub cutouts for realistic depth
    for (final c in [leftCenter, rightCenter]) {
      canvas.drawCircle(
        c,
        holeR,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.28),
            ],
            stops: const [0.76, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: holeR)),
      );
    }

    canvas.restore();
  }

  void _drawTapeSpool(
    Canvas canvas,
    Offset center,
    double outerR,
    double holeR,
  ) {
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(skin.tapeColor, Colors.black, 0.22)!,
            skin.tapeColor,
            Color.lerp(skin.tapeColor, const Color(0xFF7D4B30), 0.16)!,
            Color.lerp(skin.tapeColor, Colors.black, 0.36)!,
          ],
          stops: const [0.35, 0.65, 0.90, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: outerR)),
    );

    // Subtle wound Mylar tape rings
    final ringPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.065)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    for (double r = holeR + 3.5; r < outerR - 1.5; r += 3.8) {
      canvas.drawCircle(center, r, ringPaint);
    }

    // Sharp outer edge of tape pack
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  void _drawHub(Canvas canvas, Offset center, double radius, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    // Molded nylon/gold outer flange with 3D spherical lighting
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.28, -0.28),
          colors: [
            Color.lerp(skin.hubColor, Colors.white, 0.32)!,
            skin.hubColor,
            Color.lerp(skin.hubColor, Colors.black, 0.24)!,
          ],
          stops: const [0.0, 0.72, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );

    // Recessed molded groove & 3 rotating hub cutouts so motion is unmistakably crisp
    canvas.drawCircle(
      Offset.zero,
      radius * 0.82,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.09,
    );

    final spokePaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.13
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final startA = i * (pi * 2 / 3) + 0.22;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius * 0.82),
        startA,
        0.56,
        false,
        spokePaint,
      );
    }

    // Authentic tiny leader-tape locking clip on hub rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(radius * 0.86, 0),
          width: radius * 0.22,
          height: radius * 0.13,
        ),
        Radius.circular(radius * 0.04),
      ),
      Paint()..color = skin.labelAccent,
    );

    // Deep hollow spindle hole
    canvas.drawCircle(
      Offset.zero,
      radius * 0.65,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(skin.hubTeethColor, Colors.black, 0.45)!,
            skin.hubTeethColor,
          ],
        ).createShader(
          Rect.fromCircle(center: Offset.zero, radius: radius * 0.65),
        ),
    );

    // 6 Precision drive spline teeth pointing inward
    final toothPaint = Paint()..color = skin.hubColor;
    final toothShadow = Paint()..color = Colors.black.withValues(alpha: 0.30);
    for (int i = 0; i < 6; i++) {
      final a = (pi * 2 / 6) * i;
      canvas.save();
      canvas.rotate(a);
      final tooth = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(radius * 0.55, 0),
          width: radius * 0.28,
          height: radius * 0.17,
        ),
        Radius.circular(radius * 0.04),
      );
      canvas.drawRRect(tooth.shift(const Offset(0.5, 0.7)), toothShadow);
      canvas.drawRRect(tooth, toothPaint);
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CassettePhotoReelsPainter old) {
    return old.skin.id != skin.id ||
        (old.progress - progress).abs() > 0.0005 ||
        (old.leftReelAngle - leftReelAngle).abs() > 0.002 ||
        (old.rightReelAngle - rightReelAngle).abs() > 0.002;
  }
}

/// Layer 3 (Front): Renders the glossy acrylic window glass reflections,
/// precision `100 · 50 · 0` window scale ticks, and authentic handwritten
/// ballpoint-pen song title & artist (`CassetteHand`) on the real photographic
/// white paper INDEX lines.
class CassettePhotoOverlayPainter extends CustomPainter {
  static final Map<String, TextPainter> _textCache = <String, TextPainter>{};

  final CassetteSkin skin;
  final CassettePhotoSpec spec;
  final String title;
  final String subtitle;
  final bool isSideB;
  final bool isStream;

  const CassettePhotoOverlayPainter({
    required this.skin,
    required this.spec,
    required this.title,
    required this.subtitle,
    required this.isSideB,
    required this.isStream,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final winRect = Rect.fromLTRB(
      w * spec.windowNorm.left,
      h * spec.windowNorm.top,
      w * spec.windowNorm.right,
      h * spec.windowNorm.bottom,
    );

    // 1. Glossy acrylic glass & subtle recessed shadow over the center tape window
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(winRect, const Radius.circular(4)));

    // Top recessed shadow from molded bezel
    canvas.drawRect(
      Rect.fromLTWH(winRect.left, winRect.top, winRect.width, winRect.height * 0.22),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.42),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromLTWH(
            winRect.left,
            winRect.top,
            winRect.width,
            winRect.height * 0.22,
          ),
        ),
    );

    // Precision 100 · 50 · 0 glass scale ticks (skipped if already printed on shell)
    if (!spec.hasPrintedGauge) {
      final tickYBottom = winRect.top + winRect.height * 0.66;
      final tickPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.72)
        ..strokeWidth = max(0.8, w * 0.0020);
      for (int i = 0; i <= 10; i++) {
        final x = winRect.left + winRect.width * (0.08 + 0.84 * (i / 10.0));
        final isMajor = i == 0 || i == 5 || i == 10;
        final tickH = winRect.height * (isMajor ? 0.22 : 0.13);
        canvas.drawLine(
          Offset(x, tickYBottom),
          Offset(x, tickYBottom - tickH),
          tickPaint,
        );
      }

      if (w >= 200) {
        final numStyle = TextStyle(
          color: Colors.white.withValues(alpha: 0.82),
          fontSize: max(6.5, winRect.height * 0.18),
          fontWeight: FontWeight.w800,
          fontFamily: 'monospace',
          shadows: const [
            Shadow(color: Colors.black87, blurRadius: 2),
          ],
        );
        final numY = winRect.top + winRect.height * 0.70;
        _paintText(
          canvas,
          '100',
          Offset(winRect.left + winRect.width * 0.04, numY),
          winRect.width * 0.30,
          numStyle,
        );
        _paintText(
          canvas,
          '50',
          Offset(winRect.left + winRect.width * 0.35, numY),
          winRect.width * 0.30,
          numStyle,
          align: TextAlign.center,
        );
        _paintText(
          canvas,
          '0',
          Offset(winRect.left + winRect.width * 0.66, numY),
          winRect.width * 0.30,
          numStyle,
          align: TextAlign.right,
        );
      }
    }

    // Crisp diagonal clear acrylic reflections
    final glare1 = Path()
      ..moveTo(winRect.left + winRect.width * 0.14, winRect.top)
      ..lineTo(winRect.left + winRect.width * 0.36, winRect.top)
      ..lineTo(winRect.left + winRect.width * 0.18, winRect.bottom)
      ..lineTo(winRect.left - winRect.width * 0.04, winRect.bottom)
      ..close();
    canvas.drawPath(glare1, Paint()..color = Colors.white.withValues(alpha: 0.10));

    final glare2 = Path()
      ..moveTo(winRect.left + winRect.width * 0.62, winRect.top)
      ..lineTo(winRect.left + winRect.width * 0.72, winRect.top)
      ..lineTo(winRect.left + winRect.width * 0.54, winRect.bottom)
      ..lineTo(winRect.left + winRect.width * 0.44, winRect.bottom)
      ..close();
    canvas.drawPath(glare2, Paint()..color = Colors.white.withValues(alpha: 0.07));

    canvas.restore();

    // 2. Handwritten ballpoint-pen song title & artist on the real photographic white INDEX lines!
    final idxRect = Rect.fromLTRB(
      w * spec.indexNorm.left,
      h * spec.indexNorm.top,
      w * spec.indexNorm.right,
      h * spec.indexNorm.bottom,
    );

    final displayTitle = title.trim().isEmpty
        ? 'RetroTape Mix \'86'
        : (isStream ? 'FM · ${title.trim()}' : title.trim());
    final displaySub = subtitle.trim().isEmpty
        ? (isSideB ? 'Lado B · Stereo' : 'Lado A · Stereo')
        : subtitle.trim();

    canvas.save();
    canvas.clipRect(idxRect.inflate(6.0));
    canvas.translate(idxRect.left, idxRect.top);
    canvas.rotate(-0.010); // Natural slight hand-written angle

    final titleSize = (idxRect.height * 0.48).clamp(8.5, h * 0.082);
    final subSize = (idxRect.height * 0.34).clamp(7.0, h * 0.056);

    // Ballpoint-pen ink (slightly translucent 0.88 alpha so real paper grain shows through!)
    _paintText(
      canvas,
      displayTitle,
      Offset(2, idxRect.height * 0.02),
      idxRect.width - 6,
      TextStyle(
        color: skin.inkColor.withValues(alpha: 0.88),
        fontFamily: 'CassetteHand',
        fontWeight: FontWeight.w700,
        fontSize: titleSize,
        height: 1.0,
      ),
      maxLines: 1,
    );

    _paintText(
      canvas,
      displaySub,
      Offset(4, idxRect.height * 0.50),
      idxRect.width - 10,
      TextStyle(
        color: skin.inkColor.withValues(alpha: 0.76),
        fontFamily: 'CassetteHand',
        fontWeight: FontWeight.w400,
        fontSize: subSize,
        height: 1.02,
      ),
      maxLines: 1,
    );

    // Small handwritten "LADO B" stamp in upper-right when cassette is flipped to Side B
    if (isSideB && w >= 180) {
      _paintText(
        canvas,
        'LADO B',
        Offset(idxRect.width * 0.74, -idxRect.height * 0.08),
        idxRect.width * 0.26,
        TextStyle(
          color: const Color(0xFFB82424).withValues(alpha: 0.84),
          fontFamily: 'CassetteHand',
          fontWeight: FontWeight.w700,
          fontSize: (idxRect.height * 0.26).clamp(7.0, 14.0),
        ),
        align: TextAlign.right,
      );
    }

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
    if (maxWidth <= 4) return;
    final key =
        '$text|${maxWidth.round()}|${style.fontSize?.toStringAsFixed(1)}|${style.color?.toARGB32()}|${style.fontWeight?.index}|${style.fontFamily}|${align.index}|$maxLines';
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
  bool shouldRepaint(covariant CassettePhotoOverlayPainter old) {
    return old.skin.id != skin.id ||
        old.title != title ||
        old.subtitle != subtitle ||
        old.isSideB != isSideB ||
        old.isStream != isStream;
  }
}

/// Lightweight static photorealistic cassette thumbnail for the Skins picker grid.
class CassetteSkinThumbnail extends StatelessWidget {
  final CassetteSkin skin;
  final String title;
  final String subtitle;

  const CassetteSkinThumbnail({
    super.key,
    required this.skin,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final spec = skin.photoSpec;
    if (spec == null) {
      return const SizedBox.shrink();
    }
    return AspectRatio(
      aspectRatio: 1.58,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(
            painter: CassettePhotoReelsPainter(
              skin: skin,
              spec: spec,
              progress: 0.36,
              leftReelAngle: 0.4,
              rightReelAngle: 1.2,
            ),
          ),
          Image.asset(
            spec.assetPath,
            fit: BoxFit.fill,
            cacheWidth: 340,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
          ),
          CustomPaint(
            painter: CassettePhotoOverlayPainter(
              skin: skin,
              spec: spec,
              title: title,
              subtitle: subtitle,
              isSideB: false,
              isStream: false,
            ),
          ),
        ],
      ),
    );
  }
}
