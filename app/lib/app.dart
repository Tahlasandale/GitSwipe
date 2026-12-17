import 'package:flutter/material.dart';
import 'package:gitswipe/screens/home_shell.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

class GitSwipeApp extends StatelessWidget {
  const GitSwipeApp({
    super.key,
    this.autoBoot = true,
    this.loadNetworkImages = true,
  });

  final bool autoBoot;
  final bool loadNetworkImages;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'GitSwipe',
      debugShowCheckedModeBanner: false,
      theme: GitSwipeTheme.build(),
      home: HomeShell(
        autoBoot: autoBoot,
        loadNetworkImages: loadNetworkImages,
      ),
    );
  }
}
