import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/domain/local_topic_extractor.dart';
import 'package:gitswipe/core/domain/readme_rewriter.dart';
import 'package:gitswipe/core/domain/repo_file_prioritizer.dart';
import 'package:gitswipe/core/domain/search_query_builder.dart';
import 'package:gitswipe/core/models/github_repo.dart';

void main() {
  group('SearchQueryBuilder', () {
    test('detects direct owner/repo queries', () {
      expect(SearchQueryBuilder.isDirectRepoQuery('astral-sh/uv'), isTrue);
      expect(SearchQueryBuilder.isDirectRepoQuery('rust terminal'), isFalse);
      expect(SearchQueryBuilder.isDirectRepoQuery('foo/bar baz'), isFalse);
    });

    test('extracts language filter and maps aliases', () {
      final q1 = SearchQueryBuilder.buildSearchQuery('rs terminal tool');
      expect(q1, contains('language:rust'));
      expect(q1, contains('terminal tool'));
      expect(q1, contains('stars:>10'));

      final q2 = SearchQueryBuilder.buildSearchQuery('py async web');
      expect(q2, contains('language:python'));
      expect(q2, contains('async web'));
    });

    test('builds trending query from 1 month ago', () {
      final params = SearchQueryBuilder.buildTrendingParams(
        now: DateTime.utc(2026, 12, 17),
      );
      expect(params.query, 'created:>2026-11-17 stars:>100');
      expect(params.sort, 'stars');
    });

    test('builds chaos query from tags deterministically with seeded Random',
        () {
      final params = SearchQueryBuilder.buildChaosParams(
        const ['rust', 'neovim', 'tui'],
        random: Random(42),
      );
      expect(params.query, contains('stars:'));
      expect(['updated', 'stars'], contains(params.sort));
    });
  });

  group('ReadmeRewriter', () {
    const repo = GitHubRepo(
      id: 1,
      name: 'demo',
      fullName: 'alice/demo',
      ownerLogin: 'alice',
      ownerAvatarUrl: '',
      htmlUrl: 'https://github.com/alice/demo',
      defaultBranch: 'main',
    );

    test('rewrites relative markdown images and links while preserving absolutes',
        () {
      const md = '''
![Logo](./docs/logo.png)
![Banner](../assets/banner.jpg)
![Remote](https://example.com/pic.png)
[Guide](docs/guide.md)
[Anchor](#install)
[Site](https://alice.dev)
''';
      final rewritten = ReadmeRewriter.rewriteMarkdown(md, repo);
      expect(
        rewritten,
        contains(
            '![Logo](https://raw.githubusercontent.com/alice/demo/main/docs/logo.png)'),
      );
      expect(
        rewritten,
        contains(
            '![Banner](https://raw.githubusercontent.com/alice/demo/main/assets/banner.jpg)'),
      );
      expect(rewritten, contains('![Remote](https://example.com/pic.png)'));
      expect(
        rewritten,
        contains(
            '[Guide](https://github.com/alice/demo/blob/main/docs/guide.md)'),
      );
      expect(rewritten, contains('[Anchor](#install)'));
      expect(rewritten, contains('[Site](https://alice.dev)'));
    });
  });

  group('LocalTopicExtractor', () {
    test('extracts top relevant lowercase topics excluding stopwords', () {
      const repos = [
        GitHubRepo(
          id: 1,
          name: 'neovim-config',
          fullName: 'u/neovim-config',
          ownerLogin: 'u',
          ownerAvatarUrl: '',
          htmlUrl: '',
          description: 'Fast modern neovim dotfiles for rust and lua',
          language: 'Lua',
        ),
        GitHubRepo(
          id: 2,
          name: 'rust-tui',
          fullName: 'u/rust-tui',
          ownerLogin: 'u',
          ownerAvatarUrl: '',
          htmlUrl: '',
          description: 'Terminal neovim dashboard in rust',
          language: 'Rust',
        ),
      ];
      final topics = LocalTopicExtractor.extract(repos);
      expect(topics, isNotEmpty);
      expect(topics.take(3), containsAll(['rust', 'neovim']));
      expect(topics, isNot(contains('modern')));
      expect(topics, isNot(contains('fast')));
    });

    test('normalizes tags cleanly', () {
      expect(LocalTopicExtractor.normalizeTag('  Rust!@# '), 'rust');
      expect(LocalTopicExtractor.normalizeTag('my_tag-1'), 'my_tag-1');
    });
  });

  group('RepoFilePrioritizer', () {
    test('filters noise, prioritizes key files, and caps at 15', () {
      final entries = <GitTreeEntry>[
        const GitTreeEntry(
            path: 'node_modules/foo/index.js', type: 'blob', url: 'u0'),
        const GitTreeEntry(path: 'dist/bundle.min.js', type: 'blob', url: 'u1'),
        const GitTreeEntry(path: 'src/utils/helper.dart', type: 'blob', url: 'u2'),
        const GitTreeEntry(path: 'README.md', type: 'blob', url: 'u3'),
        const GitTreeEntry(path: 'lib/main.dart', type: 'blob', url: 'u4'),
        const GitTreeEntry(path: 'pubspec.yaml', type: 'blob', url: 'u5'),
        const GitTreeEntry(path: 'assets/logo.png', type: 'blob', url: 'u6'),
        const GitTreeEntry(path: 'lib', type: 'tree', url: 'u7'),
        for (var i = 0; i < 20; i++)
          GitTreeEntry(path: 'src/mod_$i.py', type: 'blob', url: 'um$i'),
      ];

      final prioritized = RepoFilePrioritizer.selectKeyFiles(entries);
      expect(prioritized.length, 15);
      expect(
        prioritized.take(3).map((e) => e.path),
        containsAll(['README.md', 'lib/main.dart', 'pubspec.yaml']),
      );
      expect(
        prioritized.any((e) => e.path.contains('node_modules')),
        isFalse,
      );
      expect(
        prioritized.any((e) => e.path.endsWith('.png')),
        isFalse,
      );
    });
  });
}
