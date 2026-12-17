import 'package:gitswipe/core/models/github_repo.dart';

abstract final class LocalTopicExtractor {
  static const List<String> defaultChaosTags = [
    'web',
    'tool',
    'game',
    'ai',
    'cli',
    'minimal',
    'automation',
    'ricing',
    'tui',
    'chat',
    'distro',
    'xfce',
    'window manager',
    'hyprland',
    'dotfiles',
    'programming language',
  ];

  static const Set<String> _stopWords = {
    'the',
    'and',
    'for',
    'with',
    'this',
    'that',
    'from',
    'your',
    'which',
    'using',
    'into',
    'simple',
    'lightweight',
    'fast',
    'modern',
    'tool',
    'library',
    'framework',
    'built',
    'easy',
    'awesome',
    'project',
    'app',
    'application',
    'code',
    'free',
    'open',
    'source',
    'official',
    'github',
    'written',
    'based',
    'support',
    'supports',
    'system',
    'utility',
    'utilities',
    'collection',
    'template',
    'starter',
    'boilerplate',
  };

  static String normalizeTag(String raw) {
    return raw
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\-_ ]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static List<String> extract(List<GitHubRepo> sourceRepos, {int maxTags = 8}) {
    final counts = <String, int>{};
    final pool = sourceRepos
        .map((r) => '${r.name} ${r.description ?? ''} ${r.language ?? ''}')
        .join(' ')
        .toLowerCase();

    final tokens = pool
        .replaceAll(RegExp(r'[^a-z0-9\-_#+]'), ' ')
        .split(RegExp(r'\s+'));

    for (final tok in tokens) {
      if (tok.length >= 3 &&
          tok.length <= 20 &&
          !_stopWords.contains(tok) &&
          !RegExp(r'^\d+$').hasMatch(tok)) {
        counts[tok] = (counts[tok] ?? 0) + 1;
      }
    }

    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(maxTags).map((e) => e.key).toList();
  }
}
