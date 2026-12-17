import 'package:flutter/foundation.dart';
import 'package:gitswipe/core/models/github_repo.dart';

enum SwipeDirection { left, right }

@immutable
class SwipeAction {
  const SwipeAction({
    required this.index,
    required this.direction,
    required this.repo,
  });

  final int index;
  final SwipeDirection direction;
  final GitHubRepo repo;
}
