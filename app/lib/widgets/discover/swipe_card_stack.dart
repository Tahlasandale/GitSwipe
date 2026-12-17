import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gitswipe/core/models/swipe_action.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

class SwipeCardStack extends StatefulWidget {
  const SwipeCardStack({
    super.key,
    required this.child,
    required this.cardKey,
    required this.onSwipe,
    this.hapticsEnabled = true,
    this.swipeThreshold = 90,
  });

  final Widget child;
  final Key cardKey;
  final ValueChanged<SwipeDirection> onSwipe;
  final bool hapticsEnabled;
  final double swipeThreshold;

  @override
  State<SwipeCardStack> createState() => _SwipeCardStackState();
}

class _SwipeCardStackState extends State<SwipeCardStack> {
  double _dx = 0;
  double _dy = 0;
  bool _isDragging = false;

  @override
  void didUpdateWidget(covariant SwipeCardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cardKey != widget.cardKey) {
      _dx = 0;
      _dy = 0;
      _isDragging = false;
    }
  }

  void _onDragStart(DragStartDetails details) {
    setState(() {
      _isDragging = true;
    });
  }

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dx += details.delta.dx;
      _dy += details.delta.dy * 0.08;
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final dx = _dx;
    setState(() {
      _isDragging = false;
      _dx = 0;
      _dy = 0;
    });

    if (dx > widget.swipeThreshold) {
      if (widget.hapticsEnabled) {
        HapticFeedback.mediumImpact();
      }
      widget.onSwipe(SwipeDirection.right);
    } else if (dx < -widget.swipeThreshold) {
      if (widget.hapticsEnabled) {
        HapticFeedback.lightImpact();
      }
      widget.onSwipe(SwipeDirection.left);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showSave = _dx > 40;
    final showSkip = _dx < -40;
    final rotation = (_dx / 380).clamp(-0.32, 0.32);

    return GestureDetector(
      key: const Key('swipe_gesture_detector'),
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: _onDragStart,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: _isDragging
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            transform: Matrix4.identity()
              ..translateByDouble(_dx, _dy, 0, 1)
              ..rotateZ(rotation),
            transformAlignment: Alignment.center,
            child: KeyedSubtree(
              key: widget.cardKey,
              child: widget.child,
            ),
          ),
          if (showSave || showSkip)
            Positioned(
              left: showSkip ? 20 : null,
              right: showSave ? 20 : null,
              child: IgnorePointer(
                child: Transform.rotate(
                  angle: (showSave ? 6 : -6) * math.pi / 180,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: (showSave
                              ? GitSwipeColors.emeraldSave
                              : GitSwipeColors.roseSkip)
                          .withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: (showSave
                                ? GitSwipeColors.emeraldSave
                                : GitSwipeColors.roseSkip)
                            .withValues(alpha: 0.65),
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      showSave ? 'SAUVER' : 'PASSER',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.2,
                        color: showSave
                            ? GitSwipeColors.emeraldSave
                            : GitSwipeColors.roseSkip,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
