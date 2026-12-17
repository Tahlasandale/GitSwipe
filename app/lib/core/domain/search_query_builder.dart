import 'dart:math';

class DiscoveryQueryParams {
  const DiscoveryQueryParams({
    required this.query,
    required this.sort,
  });

  final String query;
  final String sort;
}

abstract final class SearchQueryBuilder {
  static const Set<String> _knownLanguages = {
    'javascript',
    'js',
    'typescript',
    'ts',
    'python',
    'py',
    'java',
    'go',
    'golang',
    'rust',
    'rs',
    'c',
    'cpp',
    'c++',
    'c#',
    'php',
    'ruby',
    'swift',
    'kotlin',
    'html',
    'css',
    'shell',
    'bash',
    'lua',
    'dart',
    'flutter',
    'react',
    'vue',
    'svelte',
  };

  static const Map<String, String> _langAliases = {
    'js': 'javascript',
    'ts': 'typescript',
    'py': 'python',
    'rs': 'rust',
    'golang': 'go',
  };

  static bool isDirectRepoQuery(String rawQuery) {
    final trimmed = rawQuery.trim();
    return trimmed.contains('/') && !trimmed.contains(' ');
  }

  static String buildSearchQuery(String rawQuery) {
    final terms = rawQuery
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty);
    final queryParts = <String>[];
    var langFilter = '';

    for (final term in terms) {
      if (_knownLanguages.contains(term)) {
        final lang = _langAliases[term] ?? term;
        langFilter = 'language:$lang';
      } else {
        queryParts.add(term);
      }
    }

    final cleanQuery = queryParts.join(' ');
    return '$cleanQuery in:name,description,topics $langFilter stars:>10'
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static DiscoveryQueryParams buildTrendingParams({DateTime? now}) {
    final base = (now ?? DateTime.now()).toUtc();
    final targetMonth = base.month - 1;
    final monthAgo = DateTime.utc(base.year, targetMonth, base.day);
    final y = monthAgo.year.toString().padLeft(4, '0');
    final m = monthAgo.month.toString().padLeft(2, '0');
    final d = monthAgo.day.toString().padLeft(2, '0');
    return DiscoveryQueryParams(
      query: 'created:>$y-$m-$d stars:>100',
      sort: 'stars',
    );
  }

  static DiscoveryQueryParams buildChaosParams(
    List<String> tags, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final effectiveTags = tags.isEmpty ? const ['cli', 'rust', 'ai'] : tags;
    final keyword = effectiveTags[rng.nextInt(effectiveTags.length)];
    final r = rng.nextDouble();
    final starsParam = r < 0.3
        ? 'stars:100..500'
        : r > 0.7
            ? 'stars:>5000'
            : 'stars:500..5000';
    return DiscoveryQueryParams(
      query: '$keyword $starsParam',
      sort: rng.nextBool() ? 'updated' : 'stars',
    );
  }
}
