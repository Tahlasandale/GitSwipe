import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

class SwipeActionBar extends StatelessWidget {
  const SwipeActionBar({
    super.key,
    required this.onSkip,
    required this.onUndo,
    required this.onSave,
    required this.canUndo,
    this.enabled = true,
    this.hapticsEnabled = true,
  });

  final VoidCallback onSkip;
  final VoidCallback onUndo;
  final VoidCallback onSave;
  final bool canUndo;
  final bool enabled;
  final bool hapticsEnabled;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _CircleGlassButton(
          key: const Key('btn_swipe_skip'),
          tooltip: 'Passer',
          size: 58,
          icon: Icons.close_rounded,
          iconSize: 28,
          color: GitSwipeColors.roseSkip,
          enabled: enabled,
          onTap: () {
            if (hapticsEnabled) HapticFeedback.lightImpact();
            onSkip();
          },
        ),
        const SizedBox(width: 24),
        _CircleGlassButton(
          key: const Key('btn_swipe_undo'),
          tooltip: 'Annuler',
          size: 46,
          icon: Icons.undo_rounded,
          iconSize: 21,
          color: GitSwipeColors.amberUndo,
          enabled: canUndo,
          onTap: () {
            if (hapticsEnabled) HapticFeedback.selectionClick();
            onUndo();
          },
        ),
        const SizedBox(width: 24),
        _CircleGlassButton(
          key: const Key('btn_swipe_save'),
          tooltip: 'Sauvegarder',
          size: 58,
          icon: Icons.favorite_rounded,
          iconSize: 26,
          color: GitSwipeColors.emeraldSave,
          enabled: enabled,
          onTap: () {
            if (hapticsEnabled) HapticFeedback.mediumImpact();
            onSave();
          },
        ),
      ],
    );
  }
}

class _CircleGlassButton extends StatelessWidget {
  const _CircleGlassButton({
    super.key,
    required this.tooltip,
    required this.size,
    required this.icon,
    required this.iconSize,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  final String tooltip;
  final double size;
  final IconData icon;
  final double iconSize;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.32,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: const Color(0x14FFFFFF),
          shape: CircleBorder(
            side: BorderSide(
              color: enabled
                  ? color.withValues(alpha: 0.4)
                  : const Color(0x1AFFFFFF),
              width: 1.2,
            ),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onTap : null,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(icon, size: iconSize, color: color),
            ),
          ),
        ),
      ),
    );
  }
}
