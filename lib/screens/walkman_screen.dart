import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../models/cassette_skin.dart';
import '../models/lyrics_model.dart';
import '../services/audio_controller.dart';
import 'karaoke_screen.dart';

/// Fullscreen immersive Walkman mode inspired by the metallic cobalt-blue
/// WM-EX610 portable cassette player with brushed silver end-cap, recessed
/// smoked viewing window showing spinning chrome tape reels, and tactile
/// lower-edge mechanical keys + REW/FF slider.
class WalkmanScreen extends StatefulWidget {
  final AudioController controller;

  const WalkmanScreen({
    super.key,
    required this.controller,
  });

  @override
  State<WalkmanScreen> createState() => _WalkmanScreenState();
}

class _WalkmanReelNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

class _WalkmanScreenState extends State<WalkmanScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  final _WalkmanReelNotifier _reelRepaint = _WalkmanReelNotifier();
  Duration _lastElapsed = Duration.zero;
  Duration _lastPaintElapsed = Duration.zero;
  double _leftAngle = 0.0;
  double _rightAngle = 0.0;
  double _currentLinearSpeed = 0.0;
  double _streamPhase = 0.0;
  bool _isAppResumed = true;

  bool _rotateToLandscape = true;
  bool _showOverlayTools = true;

  bool get _wantsMotion {
    final mode = widget.controller.transportMode;
    return mode == TapeTransportMode.playing ||
        mode == TapeTransportMode.fastForward ||
        mode == TapeTransportMode.rewind;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_syncTickerState);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _ticker = createTicker(_onTick);
    _syncTickerState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppResumed = state == AppLifecycleState.resumed;
    _syncTickerState();
  }

  void _syncTickerState() {
    final shouldRun =
        _isAppResumed && (_wantsMotion || _currentLinearSpeed.abs() > 0.002);
    if (shouldRun && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _lastPaintElapsed = Duration.zero;
      _ticker.start();
    } else if (!shouldRun && _ticker.isActive) {
      _ticker.stop();
      _lastElapsed = Duration.zero;
      _lastPaintElapsed = Duration.zero;
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0)
            .clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    final ctrl = widget.controller;
    final targetSpeed = switch (ctrl.transportMode) {
      TapeTransportMode.playing => 1.0,
      TapeTransportMode.fastForward => 5.5,
      TapeTransportMode.rewind => -5.5,
      TapeTransportMode.paused => 0.0,
      TapeTransportMode.stopped => 0.0,
    };

    _currentLinearSpeed +=
        (targetSpeed - _currentLinearSpeed) * min(1.0, dt * 10.0);

    if (_currentLinearSpeed.abs() < 0.002 && targetSpeed == 0.0) {
      _currentLinearSpeed = 0.0;
      _ticker.stop();
      return;
    }

    final isStream = ctrl.currentItem?.isStream ?? false;
    if (isStream && _currentLinearSpeed.abs() > 0.05) {
      _streamPhase += dt * 0.04 * _currentLinearSpeed.sign;
    }

    final p = _effectiveProgress();
    const minR = 1.0;
    const maxR = 2.15;
    final leftR = sqrt(minR * minR + (1.0 - p) * (maxR * maxR - minR * minR));
    final rightR = sqrt(minR * minR + p * (maxR * maxR - minR * minR));

    const baseRadPerSec = 3.2;
    _leftAngle =
        (_leftAngle + (baseRadPerSec * _currentLinearSpeed / leftR) * dt) %
            (pi * 2);
    _rightAngle =
        (_rightAngle + (baseRadPerSec * _currentLinearSpeed / rightR) * dt) %
            (pi * 2);

    // Cap GPU repaints to ~30 FPS without rebuilding the whole Walkman widget tree.
    if ((elapsed - _lastPaintElapsed).inMilliseconds >= 33) {
      _lastPaintElapsed = elapsed;
      _reelRepaint.notify();
    }
  }

  double _effectiveProgress() {
    final ctrl = widget.controller;
    if (ctrl.currentItem?.isStream ?? false) {
      return 0.5 + 0.28 * sin(_streamPhase);
    }
    return ctrl.progress.clamp(0.0, 1.0);
  }

  String _formatDuration(Duration d) {
    final totalSec = d.inSeconds.clamp(0, 359999);
    final mins = (totalSec ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSec % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_syncTickerState);
    _ticker.dispose();
    _reelRepaint.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isNaturallyPortrait = screenSize.height > screenSize.width;
    final applyRotation = isNaturallyPortrait && _rotateToLandscape;

    return Scaffold(
      backgroundColor: const Color(0xFF040507),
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
              String? liveTranslated;
              if (ctrl.currentLyrics != null && ctrl.currentLyrics!.hasSynced) {
                final idx = ctrl.currentLyrics!.activeIndexAt(
                  ctrl.position,
                  offset: Duration(milliseconds: ctrl.lyricsOffsetMs),
                );
                if (idx >= 0 && idx < ctrl.currentLyrics!.syncedLines.length) {
                  liveLyric = ctrl.currentLyrics!.syncedLines[idx].text;
                  liveTranslated = ctrl.currentActiveTranslatedLyricLine();
                }
              }

              return Stack(
                children: [
                  // Subtle glossy dark-studio spotlight backdrop
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment(0, -0.1),
                          radius: 1.05,
                          colors: [
                            Color(0xFF1A1E26),
                            Color(0xFF08090C),
                            Color(0xFF030405),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Center WM-EX610 Metallic Cobalt-Blue Walkman Unit
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 34),
                      child: AspectRatio(
                        aspectRatio: 1.56,
                        child: _buildWalkmanChassis(ctrl, isStream),
                      ),
                    ),
                  ),

                  // Subtle bottom track & live lyric readout on the studio floor
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 6,
                    child: IgnorePointer(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (liveLyric != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 3),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    ctrl.translationMode ==
                                                LyricsTranslationMode
                                                    .spanishOnly &&
                                            liveTranslated != null
                                        ? liveTranslated
                                        : liveLyric,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Color(0xFFFFE599),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (ctrl.translationMode ==
                                          LyricsTranslationMode.bilingual &&
                                      liveTranslated != null &&
                                      liveTranslated.toLowerCase() !=
                                          liveLyric.trim().toLowerCase())
                                    Text(
                                      liveTranslated,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Color(0xFF42F59B),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          Text(
                            '${item?.title ?? "RETROTAPE"}  ·  ${isStream ? "LIVE FM" : "${_formatDuration(ctrl.position)} / ${_formatDuration(ctrl.duration)}"}  ·  ${ctrl.currentSkin.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.55),
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Unobtrusive top-right floating utility pills (outside the hardware)
                  if (_showOverlayTools)
                    Positioned(
                      top: 6,
                      right: 10,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _StudioPillIcon(
                            icon: Icons.mic_external_on_rounded,
                            tooltip: 'Modo Karaoke a pantalla completa',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      KaraokeScreen(controller: ctrl),
                                ),
                              );
                            },
                          ),
                          const SizedBox(width: 6),
                          _StudioPillIcon(
                            icon: Icons.album_rounded,
                            tooltip: 'Cambiar cassette (${ctrl.currentSkin.name})',
                            onTap: ctrl.cycleNextSkin,
                          ),
                          if (isNaturallyPortrait) ...[
                            const SizedBox(width: 6),
                            _StudioPillIcon(
                              icon: Icons.screen_rotation_rounded,
                              tooltip: 'Rotar vista',
                              onTap: () => setState(
                                () => _rotateToLandscape = !_rotateToLandscape,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          _StudioPillIcon(
                            icon: Icons.close_rounded,
                            tooltip: 'Salir del modo Walkman',
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWalkmanChassis(AudioController ctrl, bool isStream) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.92),
            blurRadius: 32,
            offset: const Offset(0, 18),
          ),
          BoxShadow(
            color: const Color(0xFF3E63A8).withValues(alpha: 0.16),
            blurRadius: 20,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // MAIN METALLIC COBALT-BLUE BODY + BOTTOM CONTROL RIM
            Expanded(
              flex: 89,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF47608B),
                      Color(0xFF32486E),
                      Color(0xFF233555),
                      Color(0xFF1A2944),
                    ],
                    stops: [0.0, 0.34, 0.72, 1.0],
                  ),
                ),
                child: Column(
                  children: [
                    // UPPER METALLIC LID (Logo + LEDs + Recessed Cassette Window + WALKMAN)
                    Expanded(
                      flex: 82,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(
                          () => _showOverlayTools = !_showOverlayTools,
                        ),
                        onDoubleTap: ctrl.flipSide,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: Colors.white.withValues(alpha: 0.28),
                                width: 1.4,
                              ),
                              left: BorderSide(
                                color: Colors.white.withValues(alpha: 0.18),
                                width: 1.2,
                              ),
                              bottom: BorderSide(
                                color: Colors.black.withValues(alpha: 0.55),
                                width: 1.6,
                              ),
                            ),
                          ),
                          child: LayoutBuilder(
                            builder: (context, c) {
                              final w = c.maxWidth;
                              final h = c.maxHeight;
                              return Stack(
                                children: [
                                  // Top-left crisp serif brand mark
                                  Positioned(
                                    left: w * 0.085,
                                    top: h * 0.085,
                                    child: Text(
                                      'RETRO',
                                      style: TextStyle(
                                        color: const Color(0xFFF3F6FC),
                                        fontFamily: 'serif',
                                        fontSize: max(15.0, h * 0.092),
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 2.6,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.45),
                                            offset: const Offset(0, 1.2),
                                            blurRadius: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),

                                  // Top-right BATT pinhole + glowing blue Bluetooth/Power LED
                                  Positioned(
                                    right: w * 0.075,
                                    top: h * 0.11,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'BATT',
                                          style: TextStyle(
                                            color: const Color(0xFFC4D1E6)
                                                .withValues(alpha: 0.72),
                                            fontSize: max(7.5, h * 0.032),
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: ctrl.isPlaying
                                                ? const Color(0xFF42F59B)
                                                : const Color(0xFF172236),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.25),
                                              width: 0.8,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Container(
                                          width: 12,
                                          height: 12,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: ctrl.isPlaying
                                                ? const Color(0xFF3399FF)
                                                : const Color(0xFF214D8C),
                                            boxShadow: [
                                              BoxShadow(
                                                color: const Color(0xFF3399FF)
                                                    .withValues(
                                                  alpha: ctrl.isPlaying
                                                      ? 0.95
                                                      : 0.45,
                                                ),
                                                blurRadius:
                                                    ctrl.isPlaying ? 12 : 5,
                                                spreadRadius:
                                                    ctrl.isPlaying ? 1.5 : 0.5,
                                              ),
                                            ],
                                          ),
                                          child: const Icon(
                                            Icons.bluetooth_rounded,
                                            size: 8.5,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // CENTER RECESSED VIEWING WINDOW (exact WM-EX610 style!)
                                  Positioned(
                                    left: w * 0.078,
                                    right: w * 0.078,
                                    top: h * 0.285,
                                    height: h * 0.345,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0A0C10),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: const Color(0xFF101520),
                                          width: 2.2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.white
                                                .withValues(alpha: 0.22),
                                            offset: const Offset(0, 1.2),
                                            blurRadius: 1,
                                          ),
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.7),
                                            offset: const Offset(0, -1.5),
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                      child: RepaintBoundary(
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: CustomPaint(
                                            painter: _WalkmanWindowPainter(
                                              skin: ctrl.currentSkin,
                                              isSideB: ctrl.isSideB,
                                              isStream: isStream,
                                              progressGetter:
                                                  _effectiveProgress,
                                              leftAngleGetter: () => _leftAngle,
                                              rightAngleGetter: () =>
                                                  _rightAngle,
                                              repaint: _reelRepaint,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),

                                  // LOWER CENTER WALKMAN / WM-EX610 EMBLEM
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: h * 0.075,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'WALKMAN',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: const Color(0xFFDCE4F2)
                                                .withValues(alpha: 0.92),
                                            fontSize: max(18.0, h * 0.118),
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 4.0,
                                            height: 1.0,
                                          ),
                                        ),
                                        SizedBox(height: h * 0.018),
                                        Text(
                                          'WM-EX610',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: const Color(0xFFC2CEE0)
                                                .withValues(alpha: 0.78),
                                            fontSize: max(9.5, h * 0.052),
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 1.8,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),

                    // BOTTOM CHAMFERED DARK-BLUE MECHANICAL CONTROL EDGE
                    Expanded(
                      flex: 18,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xFF1D2D49),
                              Color(0xFF142036),
                              Color(0xFF0E1728),
                            ],
                          ),
                        ),
                        child: Row(
                          children: [
                            // Left red-dot circular button (cycles cassette skin!)
                            _RedDotEdgeButton(
                              onTap: ctrl.cycleNextSkin,
                            ),
                            const SizedBox(width: 8),

                            // 4 sculpted metallic transport buttons (|<<, ▶, >>|, ■)
                            Expanded(
                              flex: 52,
                              child: Row(
                                children: [
                                  _EdgeTransportKey(
                                    icon: Icons.skip_previous_rounded,
                                    onTap: ctrl.previousTrack,
                                  ),
                                  const SizedBox(width: 3),
                                  _EdgeTransportKey(
                                    icon: ctrl.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    active: ctrl.isPlaying,
                                    onTap: ctrl.togglePlayPause,
                                  ),
                                  const SizedBox(width: 3),
                                  _EdgeTransportKey(
                                    icon: Icons.skip_next_rounded,
                                    onTap: ctrl.nextTrack,
                                  ),
                                  const SizedBox(width: 3),
                                  _EdgeTransportKey(
                                    icon: Icons.stop_rounded,
                                    active: ctrl.transportMode ==
                                        TapeTransportMode.stopped,
                                    onTap: ctrl.stop,
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(width: 10),

                            // Classic sliding REW <-> FF recessed lever switch (tap or hold!)
                            Expanded(
                              flex: 28,
                              child: _RewFfSlideSwitch(
                                mode: ctrl.transportMode,
                                onRewind: ctrl.rewindBurst,
                                onRewindHoldStart: () =>
                                    ctrl.startContinuousScrub(forward: false),
                                onRewindHoldEnd: ctrl.stopContinuousScrub,
                                onFastForward: ctrl.fastForwardBurst,
                                onFastForwardHoldStart: () =>
                                    ctrl.startContinuousScrub(forward: true),
                                onFastForwardHoldEnd: ctrl.stopContinuousScrub,
                              ),
                            ),

                            const SizedBox(width: 10),

                            // Authentic DC IN 5V + Headphone jack micro-detail
                            const _PortDetailBadge(),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // RIGHT MACHINED BRUSHED-SILVER ALUMINUM END-CAP
            Expanded(
              flex: 11,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFE6EBF2),
                      Color(0xFFC5CDD9),
                      Color(0xFF9EA8B7),
                      Color(0xFF7F8A9B),
                    ],
                  ),
                  border: Border(
                    left: BorderSide(
                      color: Colors.black.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Side mechanical OPEN / HOLD slot detail
                    Container(
                      width: 14,
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFF5D6675),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.4),
                          width: 0.8,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: List.generate(
                          4,
                          (_) => Container(
                            width: 7,
                            height: 2,
                            color: const Color(0xFF2E3440),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints the close-up smoked-glass cassette viewing window inside the WM-EX610 lid.
class _WalkmanWindowPainter extends CustomPainter {
  final CassetteSkin skin;
  final bool isSideB;
  final bool isStream;
  final double Function() progressGetter;
  final double Function() leftAngleGetter;
  final double Function() rightAngleGetter;

  const _WalkmanWindowPainter({
    required this.skin,
    required this.isSideB,
    required this.isStream,
    required this.progressGetter,
    required this.leftAngleGetter,
    required this.rightAngleGetter,
    super.repaint,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Deep smoked acrylic interior
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF0A0C10),
            Color.lerp(const Color(0xFF141820), skin.shellPrimary, 0.25)!,
            const Color(0xFF080A0E),
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Subtle cassette shell contour inside the viewing window
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.04, h * 0.08, w * 0.92, h * 0.84),
        const Radius.circular(6),
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Left & right reel positions matching the wide WM-EX610 window
    final leftCenter = Offset(w * 0.295, h * 0.50);
    final rightCenter = Offset(w * 0.705, h * 0.50);
    final hubRadius = h * 0.34;
    final minTapeR = hubRadius * 1.18;
    final maxTapeR = h * 0.86;

    final p = progressGetter().clamp(0.0, 1.0);
    final leftTapeR = sqrt(
      minTapeR * minTapeR + (1.0 - p) * (maxTapeR * maxTapeR - minTapeR * minTapeR),
    );
    final rightTapeR = sqrt(
      minTapeR * minTapeR + p * (maxTapeR * maxTapeR - minTapeR * minTapeR),
    );

    // Magnetic tape packs
    _drawTapePack(canvas, leftCenter, leftTapeR, hubRadius);
    _drawTapePack(canvas, rightCenter, rightTapeR, hubRadius);

    // Metallic chrome / skin-tinted spinning hubs
    _drawChromeHub(canvas, leftCenter, hubRadius, leftAngleGetter());
    _drawChromeHub(canvas, rightCenter, hubRadius, rightAngleGetter());

    // Subtle dark smoked glass tint + authentic cassette markings printed on tape
    _paintCenteredLabel(
      canvas,
      skin.biasText.split('·').first.trim(),
      Offset(w * 0.32, h * 0.42),
      w * 0.36,
      TextStyle(
        color: Colors.white.withValues(alpha: 0.72),
        fontSize: max(8.5, h * 0.115),
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ),
    );

    // Bottom-left brand text inside window (like "SONY" / "maxell" in the photo)
    _paintLeftLabel(
      canvas,
      skin.brandHeader.split(' ').first.toUpperCase(),
      Offset(w * 0.035, h * 0.68),
      w * 0.25,
      TextStyle(
        color: skin.labelAccent.withValues(alpha: 0.85),
        fontSize: max(10.0, h * 0.17),
        fontWeight: FontWeight.w900,
        letterSpacing: 1.4,
      ),
    );

    // Bottom-right length/type marking (like "50" / "90" in the photo)
    _paintRightLabel(
      canvas,
      isStream ? 'FM' : skin.typeBadge.replaceAll(RegExp(r'[^0-9A-Z]'), ''),
      Offset(w * 0.72, h * 0.66),
      w * 0.24,
      TextStyle(
        color: Colors.white.withValues(alpha: 0.80),
        fontSize: max(11.0, h * 0.22),
        fontWeight: FontWeight.w400,
        fontStyle: FontStyle.italic,
      ),
    );

    // Realistic diagonal acrylic glass glare across window
    final glare1 = Path()
      ..moveTo(w * 0.12, 0)
      ..lineTo(w * 0.26, 0)
      ..lineTo(w * 0.16, h)
      ..lineTo(w * 0.04, h)
      ..close();
    canvas.drawPath(
      glare1,
      Paint()..color = Colors.white.withValues(alpha: 0.075),
    );

    final glare2 = Path()
      ..moveTo(w * 0.54, 0)
      ..lineTo(w * 0.60, 0)
      ..lineTo(w * 0.50, h)
      ..lineTo(w * 0.44, h)
      ..close();
    canvas.drawPath(
      glare2,
      Paint()..color = Colors.white.withValues(alpha: 0.045),
    );

    // Top inner glass shadow for authentic recessed depth
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h * 0.16),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.68),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.16)),
    );
  }

  void _drawTapePack(
    Canvas canvas,
    Offset center,
    double outerR,
    double hubR,
  ) {
    canvas.drawCircle(center, outerR, Paint()..color = skin.tapeColor);
    final windPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (double r = hubR + 4.5; r < outerR - 1.5; r += 4.8) {
      canvas.drawCircle(center, r, windPaint);
    }
    canvas.drawCircle(
      center,
      outerR,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  void _drawChromeHub(
    Canvas canvas,
    Offset center,
    double radius,
    double angle,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);

    // Brushed metallic chrome outer flange
    canvas.drawCircle(
      Offset.zero,
      radius,
      Paint()
        ..shader = SweepGradient(
          colors: [
            Color.lerp(const Color(0xFFB5BDCB), skin.hubColor, 0.35)!,
            const Color(0xFF49515E),
            Color.lerp(const Color(0xFFE5EBF5), skin.hubColor, 0.35)!,
            const Color(0xFF3A414D),
            Color.lerp(const Color(0xFFB5BDCB), skin.hubColor, 0.35)!,
          ],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );

    // 3 classic Walkman radial hub cutouts
    final cutoutPaint = Paint()..color = const Color(0xFF141820);
    for (int i = 0; i < 3; i++) {
      final a = (pi * 2 / 3) * i;
      canvas.save();
      canvas.rotate(a);
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: radius * 0.80),
        -0.36,
        0.72,
        true,
        cutoutPaint,
      );
      canvas.restore();
    }

    // Inner dark spindle hole
    canvas.drawCircle(
      Offset.zero,
      radius * 0.56,
      Paint()..color = const Color(0xFF0A0C10),
    );

    // 6 metallic drive teeth
    final toothPaint = Paint()..color = const Color(0xFFD5DCE8);
    for (int i = 0; i < 6; i++) {
      final a = (pi * 2 / 6) * i;
      canvas.save();
      canvas.rotate(a);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(radius * 0.49, 0),
            width: radius * 0.23,
            height: radius * 0.14,
          ),
          Radius.circular(radius * 0.03),
        ),
        toothPaint,
      );
      canvas.restore();
    }

    // Center spindle pin
    canvas.drawCircle(
      Offset.zero,
      radius * 0.16,
      Paint()..color = const Color(0xFF3E4552),
    );

    canvas.restore();
  }

  void _paintCenteredLabel(
    Canvas canvas,
    String text,
    Offset offset,
    double width,
    TextStyle style,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 1,
      ellipsis: '…',
    )..layout(minWidth: width, maxWidth: width);
    tp.paint(canvas, offset);
  }

  void _paintLeftLabel(
    Canvas canvas,
    String text,
    Offset offset,
    double width,
    TextStyle style,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: width);
    tp.paint(canvas, offset);
  }

  void _paintRightLabel(
    Canvas canvas,
    String text,
    Offset offset,
    double width,
    TextStyle style,
  ) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      maxLines: 1,
    )..layout(minWidth: width, maxWidth: width);
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _WalkmanWindowPainter old) {
    return old.skin.id != skin.id ||
        old.isSideB != isSideB ||
        old.isStream != isStream;
  }
}

class _RedDotEdgeButton extends StatelessWidget {
  final VoidCallback onTap;

  const _RedDotEdgeButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Cambiar cassette',
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF2B3548), Color(0xFF101520)],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.22),
              width: 1,
            ),
          ),
          child: Center(
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFE53935),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EdgeTransportKey extends StatelessWidget {
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _EdgeTransportKey({
    required this.icon,
    this.active = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () {
          HapticFeedback.mediumImpact();
          onTap();
        },
        child: Container(
          height: 28,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: active
                  ? const [Color(0xFF25324A), Color(0xFF151E2E)]
                  : const [Color(0xFF3E4A5E), Color(0xFF202838)],
            ),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: active
                  ? const Color(0xFF5FB0FF)
                  : Colors.white.withValues(alpha: 0.18),
              width: 1.0,
            ),
          ),
          child: Icon(
            icon,
            size: 16,
            color: active
                ? const Color(0xFF7EC8FF)
                : const Color(0xFFDCE4F2),
          ),
        ),
      ),
    );
  }
}

class _RewFfSlideSwitch extends StatelessWidget {
  final TapeTransportMode mode;
  final VoidCallback onRewind;
  final VoidCallback? onRewindHoldStart;
  final VoidCallback? onRewindHoldEnd;
  final VoidCallback onFastForward;
  final VoidCallback? onFastForwardHoldStart;
  final VoidCallback? onFastForwardHoldEnd;

  const _RewFfSlideSwitch({
    required this.mode,
    required this.onRewind,
    this.onRewindHoldStart,
    this.onRewindHoldEnd,
    required this.onFastForward,
    this.onFastForwardHoldStart,
    this.onFastForwardHoldEnd,
  });

  @override
  Widget build(BuildContext context) {
    final align = switch (mode) {
      TapeTransportMode.rewind => Alignment.centerLeft,
      TapeTransportMode.fastForward => Alignment.centerRight,
      _ => Alignment.center,
    };

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'REW',
              style: TextStyle(
                color: Color(0xFF9EB0CC),
                fontSize: 7.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            Text(
              'FF',
              style: TextStyle(
                color: Color(0xFF9EB0CC),
                fontSize: 7.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Container(
          height: 16,
          decoration: BoxDecoration(
            color: const Color(0xFF0A0F1A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.16),
              width: 0.9,
            ),
          ),
          child: Stack(
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 160),
                alignment: align,
                child: Container(
                  width: 26,
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF56637A), Color(0xFF2B3547)],
                    ),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        onRewind();
                      },
                      onLongPressStart: onRewindHoldStart == null
                          ? null
                          : (_) {
                              HapticFeedback.heavyImpact();
                              onRewindHoldStart?.call();
                            },
                      onLongPressEnd: onRewindHoldEnd == null
                          ? null
                          : (_) => onRewindHoldEnd?.call(),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        onFastForward();
                      },
                      onLongPressStart: onFastForwardHoldStart == null
                          ? null
                          : (_) {
                              HapticFeedback.heavyImpact();
                              onFastForwardHoldStart?.call();
                            },
                      onLongPressEnd: onFastForwardHoldEnd == null
                          ? null
                          : (_) => onFastForwardHoldEnd?.call(),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PortDetailBadge extends StatelessWidget {
  const _PortDetailBadge();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 20,
          height: 6,
          decoration: BoxDecoration(
            color: const Color(0xFF070A10),
            borderRadius: BorderRadius.circular(3),
            border: Border.all(
              color: const Color(0xFF6B7B94),
              width: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'DC IN 5V',
          style: TextStyle(
            color: Color(0xFF8C9EB8),
            fontSize: 6.0,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _StudioPillIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _StudioPillIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.2),
            ),
          ),
          child: Icon(icon, size: 16, color: const Color(0xFFE6ECF5)),
        ),
      ),
    );
  }
}
