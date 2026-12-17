import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

class GlassContainer extends StatelessWidget {
  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.padding,
    this.margin,
    this.blurSigma = 22,
    this.fillColor = GitSwipeColors.panelFill,
    this.borderColor = GitSwipeColors.glassBorder,
    this.enableBlur = true,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blurSigma;
  final Color fillColor;
  final Color borderColor;
  final bool enableBlur;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final decorated = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: radius,
        border: Border.all(color: borderColor, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 28,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: child,
      ),
    );

    return Container(
      margin: margin,
      child: ClipRRect(
        borderRadius: radius,
        child: enableBlur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
                child: decorated,
              )
            : decorated,
      ),
    );
  }
}
