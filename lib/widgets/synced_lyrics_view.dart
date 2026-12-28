import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Auto-centering synchronized lyrics scroller that measures the exact rendered
/// geometry of every lyric line via [RenderAbstractViewport.getOffsetToReveal]
/// at alignment `0.5`, so the active phrase always stays centered in the middle
/// of the viewport regardless of line wrapping, font size (`A-`/`A+`), or
/// bilingual Spanish translations.
class SyncedLyricsView extends StatefulWidget {
  final String trackKey;
  final int lineCount;
  final int activeIndex;
  final String layoutSignature;
  final double horizontalPadding;
  final double topViewportFactor;
  final double bottomViewportFactor;
  final Color accentColor;
  final Color surfaceColor;
  final Color borderColor;
  final Widget Function(
    BuildContext context,
    int index,
    bool isCurrent,
    bool isPast,
    VoidCallback onUserSeek,
  ) itemBuilder;

  const SyncedLyricsView({
    super.key,
    required this.trackKey,
    required this.lineCount,
    required this.activeIndex,
    required this.layoutSignature,
    required this.accentColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.itemBuilder,
    this.horizontalPadding = 16.0,
    this.topViewportFactor = 0.42,
    this.bottomViewportFactor = 0.46,
  });

  @override
  State<SyncedLyricsView> createState() => SyncedLyricsViewState();
}

class SyncedLyricsViewState extends State<SyncedLyricsView> {
  final ScrollController _scrollCtrl = ScrollController();
  List<GlobalKey> _lineKeys = const [];

  int _lastCenteredIndex = -2;
  String _lastLayoutSignature = '';
  double _lastViewportHeight = 0.0;

  bool _centerScheduled = false;
  bool _pendingAnimate = true;

  bool _userPausedAutoScroll = false;
  bool _isPointerDown = false;
  int _programmaticScrollDepth = 0;
  Timer? _resumeTimer;

  @override
  void initState() {
    super.initState();
    _syncLineKeys(resetAll: true);
    _scheduleCenter(animate: false);
  }

  @override
  void didUpdateWidget(covariant SyncedLyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.trackKey != widget.trackKey) {
      _resumeTimer?.cancel();
      _userPausedAutoScroll = false;
      _lastCenteredIndex = -2;
      _lastLayoutSignature = '';
      _syncLineKeys(resetAll: true);
      _scheduleCenter(animate: false);
      return;
    }

    _syncLineKeys(resetAll: false);

    final jumpedFar = oldWidget.activeIndex >= 0 &&
        widget.activeIndex >= 0 &&
        (widget.activeIndex - oldWidget.activeIndex).abs() > 1;
    if (jumpedFar && _userPausedAutoScroll) {
      _resumeTimer?.cancel();
      _userPausedAutoScroll = false;
    }

    final indexChanged = widget.activeIndex != _lastCenteredIndex;
    final layoutChanged = widget.layoutSignature != _lastLayoutSignature;
    if (indexChanged || layoutChanged) {
      _scheduleCenter(animate: true);
    }
  }

  @override
  void dispose() {
    _resumeTimer?.cancel();
    _scrollCtrl.dispose();
    super.dispose();
  }

  /// Immediately resumes auto-follow and centers the active line.
  void recenterNow({bool animate = true}) {
    _resumeTimer?.cancel();
    if (_userPausedAutoScroll && mounted) {
      setState(() => _userPausedAutoScroll = false);
    } else {
      _userPausedAutoScroll = false;
    }
    _lastCenteredIndex = -2;
    _scheduleCenter(animate: animate);
  }

  void _syncLineKeys({required bool resetAll}) {
    if (resetAll || _lineKeys.length != widget.lineCount) {
      _lineKeys = List<GlobalKey>.generate(
        widget.lineCount,
        (_) => GlobalKey(),
        growable: false,
      );
    }
  }

  void _pauseAutoScrollTemporarily() {
    if (!_userPausedAutoScroll && mounted) {
      setState(() => _userPausedAutoScroll = true);
    } else {
      _userPausedAutoScroll = true;
    }
    _armResumeTimer();
  }

  void _armResumeTimer() {
    _resumeTimer?.cancel();
    _resumeTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      if (_isPointerDown) {
        _armResumeTimer();
        return;
      }
      setState(() => _userPausedAutoScroll = false);
      _lastCenteredIndex = -2;
      _scheduleCenter(animate: true);
    });
  }

  void _scheduleCenter({required bool animate}) {
    if (!_centerScheduled) {
      _pendingAnimate = animate;
      _centerScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _centerScheduled = false;
        _centerActiveLine(animate: _pendingAnimate);
      });
    } else if (!animate) {
      _pendingAnimate = false;
    }
  }

  void _centerActiveLine({required bool animate}) {
    if (!mounted || !_scrollCtrl.hasClients) return;
    if (_userPausedAutoScroll) return;

    final idx = widget.activeIndex;
    _lastCenteredIndex = idx;
    _lastLayoutSignature = widget.layoutSignature;

    final pos = _scrollCtrl.position;
    double targetOffset;

    if (idx < 0 || idx >= _lineKeys.length) {
      targetOffset = pos.minScrollExtent;
    } else {
      final ctx = _lineKeys[idx].currentContext;
      final ro = ctx?.findRenderObject();
      if (ro == null || !ro.attached) return;
      final viewport = RenderAbstractViewport.maybeOf(ro);
      if (viewport == null) return;
      final revealed = viewport.getOffsetToReveal(ro, 0.5);
      targetOffset = revealed.offset.clamp(
        pos.minScrollExtent,
        pos.maxScrollExtent,
      );
    }

    if ((pos.pixels - targetOffset).abs() < 1.0) return;

    if (!animate) {
      _programmaticScrollDepth++;
      try {
        _scrollCtrl.jumpTo(targetOffset);
      } finally {
        if (_programmaticScrollDepth > 0) _programmaticScrollDepth--;
      }
      return;
    }

    _programmaticScrollDepth++;
    _scrollCtrl
        .animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    )
        .whenComplete(() {
      if (_programmaticScrollDepth > 0) {
        _programmaticScrollDepth--;
      }
    });
  }

  void _handleUserSeekTap() {
    _resumeTimer?.cancel();
    if (_userPausedAutoScroll && mounted) {
      setState(() => _userPausedAutoScroll = false);
    } else {
      _userPausedAutoScroll = false;
    }
    _lastCenteredIndex = -2;
    _scheduleCenter(animate: true);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight =
            constraints.maxHeight.isFinite ? constraints.maxHeight : 400.0;
        if ((_lastViewportHeight - viewportHeight).abs() > 8.0) {
          final hadPrevious = _lastViewportHeight > 0.0;
          _lastViewportHeight = viewportHeight;
          _scheduleCenter(animate: hadPrevious);
        }

        final topPad =
            (viewportHeight * widget.topViewportFactor).clamp(24.0, 280.0);
        final bottomPad =
            (viewportHeight * widget.bottomViewportFactor).clamp(40.0, 300.0);

        return Stack(
          children: [
            Listener(
              onPointerDown: (_) => _isPointerDown = true,
              onPointerUp: (_) {
                _isPointerDown = false;
                if (_userPausedAutoScroll) _armResumeTimer();
              },
              onPointerCancel: (_) {
                _isPointerDown = false;
                if (_userPausedAutoScroll) _armResumeTimer();
              },
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) {
                  if (notification is ScrollStartNotification &&
                      notification.dragDetails != null) {
                    _pauseAutoScrollTemporarily();
                  } else if (notification is ScrollUpdateNotification &&
                      notification.dragDetails != null) {
                    _pauseAutoScrollTemporarily();
                  } else if (notification is UserScrollNotification &&
                      notification.direction != ScrollDirection.idle &&
                      _programmaticScrollDepth == 0) {
                    _pauseAutoScrollTemporarily();
                  } else if (notification is ScrollEndNotification &&
                      _userPausedAutoScroll &&
                      !_isPointerDown) {
                    _armResumeTimer();
                  }
                  return false;
                },
                child: SingleChildScrollView(
                  controller: _scrollCtrl,
                  padding: EdgeInsets.fromLTRB(
                    widget.horizontalPadding,
                    topPad,
                    widget.horizontalPadding,
                    bottomPad,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: List<Widget>.generate(widget.lineCount, (idx) {
                      final isCurrent = idx == widget.activeIndex;
                      final isPast =
                          widget.activeIndex >= 0 && idx < widget.activeIndex;
                      return KeyedSubtree(
                        key: _lineKeys[idx],
                        child: widget.itemBuilder(
                          context,
                          idx,
                          isCurrent,
                          isPast,
                          _handleUserSeekTap,
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
            if (_userPausedAutoScroll && widget.activeIndex >= 0)
              Positioned(
                right: 14,
                bottom: 14,
                child: Material(
                  color: widget.surfaceColor.withValues(alpha: 0.94),
                  elevation: 3,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => recenterNow(animate: true),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: widget.accentColor.withValues(alpha: 0.75),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.my_location_rounded,
                            size: 15,
                            color: widget.accentColor,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Centrar',
                            style: TextStyle(
                              color: widget.accentColor,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
