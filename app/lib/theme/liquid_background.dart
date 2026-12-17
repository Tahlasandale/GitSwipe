import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

class LiquidBackground extends StatefulWidget {
  const LiquidBackground({
    super.key,
    this.animate = true,
    required this.child,
  });

  final bool animate;
  final Widget child;

  @override
  State<LiquidBackground> createState() => _LiquidBackgroundState();
}

class _LiquidBackgroundState extends State<LiquidBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    );
    if (widget.animate) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant LiquidBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: GitSwipeColors.bgSurface,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value * 2 * math.pi;
              final dx = math.sin(t) * 26;
              final dy = math.cos(t) * 22;
              return IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _RadialBlob(
                      alignment: Alignment(-0.9 + dx * 0.004, -0.85 + dy * 0.004),
                      radius: 260,
                      color: GitSwipeColors.blobIndigo.withValues(alpha: 0.42),
                    ),
                    _RadialBlob(
                      alignment: Alignment(0.9 - dx * 0.004, 0.95 - dy * 0.004),
                      radius: 300,
                      color: GitSwipeColors.blobCyan.withValues(alpha: 0.36),
                    ),
                    _RadialBlob(
                      alignment: Alignment(0.25 + dy * 0.004, -0.15 - dx * 0.004),
                      radius: 220,
                      color: GitSwipeColors.blobPurple.withValues(alpha: 0.34),
                    ),
                    _RadialBlob(
                      alignment: Alignment(-0.65 - dy * 0.003, 0.65 + dx * 0.003),
                      radius: 210,
                      color: GitSwipeColors.blobPink.withValues(alpha: 0.24),
                    ),
                  ],
                ),
              );
            },
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _RadialBlob extends StatelessWidget {
  const _RadialBlob({
    required this.alignment,
    required this.radius,
    required this.color,
  });

  final Alignment alignment;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * 0.35),
              Colors.transparent,
            ],
            stops: const [0.0, 0.45, 1.0],
          ),
        ),
      ),
    );
  }
}
