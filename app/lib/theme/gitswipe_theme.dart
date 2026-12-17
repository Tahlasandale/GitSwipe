import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

abstract final class GitSwipeColors {
  static const Color bgDeep = Color(0xFF050505);
  static const Color bgSurface = Color(0xFF0A0A0A);
  static const Color panelFill = Color(0x80141419);
  static const Color glassFill = Color(0x0DFFFFFF);
  static const Color glassBorder = Color(0x1FFFFFFF);

  static const Color blobIndigo = Color(0xFF4F46E5);
  static const Color blobCyan = Color(0xFF0EA5E9);
  static const Color blobPurple = Color(0xFF8B5CF6);
  static const Color blobPink = Color(0xFFEC4899);

  static const Color cyanAccent = Color(0xFF38BDF8);
  static const Color blueAccent = Color(0xFF3B82F6);
  static const Color emeraldSave = Color(0xFF34D399);
  static const Color roseSkip = Color(0xFFFB7185);
  static const Color amberUndo = Color(0xFFFBBF24);
  static const Color purpleTags = Color(0xFFC084FC);
}

abstract final class GitSwipeTheme {
  static ThemeData build() {
    const colorScheme = ColorScheme.dark(
      surface: GitSwipeColors.bgDeep,
      primary: GitSwipeColors.cyanAccent,
      secondary: GitSwipeColors.purpleTags,
      error: GitSwipeColors.roseSkip,
      onSurface: Colors.white,
      onPrimary: Colors.black,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: GitSwipeColors.bgDeep,
      fontFamily: 'Inter',
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xE6181822),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: GitSwipeColors.glassBorder),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0x33000000),
        hintStyle: const TextStyle(color: Color(0x66FFFFFF), fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x26FFFFFF)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x26FFFFFF)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: GitSwipeColors.blobCyan),
        ),
      ),
    );
  }

  static MarkdownStyleSheet markdownStyle(BuildContext context) {
    final base = Theme.of(context).textTheme;
    return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: base.bodyMedium?.copyWith(
        color: Colors.white.withValues(alpha: 0.85),
        fontSize: 14,
        height: 1.55,
      ),
      h1: base.titleLarge?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 20,
      ),
      h2: base.titleMedium?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 17,
      ),
      h3: base.titleSmall?.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
      a: const TextStyle(
        color: GitSwipeColors.cyanAccent,
        decoration: TextDecoration.none,
      ),
      code: const TextStyle(
        color: GitSwipeColors.cyanAccent,
        backgroundColor: Color(0x4D000000),
        fontFamily: 'monospace',
        fontSize: 12.5,
      ),
      codeblockDecoration: BoxDecoration(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x14FFFFFF)),
      ),
      blockquoteDecoration: const BoxDecoration(
        color: Color(0x08FFFFFF),
        border: Border(
          left: BorderSide(color: GitSwipeColors.cyanAccent, width: 3.5),
        ),
      ),
      horizontalRuleDecoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0x1FFFFFFF))),
      ),
      listBullet: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
    );
  }
}
