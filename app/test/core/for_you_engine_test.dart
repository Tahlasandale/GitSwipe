import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/recommendation/beta_sampler.dart';
import 'package:gitswipe/core/recommendation/for_you_engine.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';

GitHubRepo _repo(
  int id, {
  String owner = 'alice',
  String lang = 'Rust',
  List<String> topics = const ['cli', 'tui'],
  int stars = 1200,
  bool archived = false,
  DateTime? pushedAt,
}) {
  return GitHubRepo(
    id: id,
    name: 'repo_$id',
    fullName: '$owner/repo_$id',
    ownerLogin: owner,
    ownerAvatarUrl: '',
    htmlUrl: 'https://github.com/$owner/repo_$id',
    stargazersCount: stars,
    language: lang,
    topics: topics,
    archived: archived,
    pushedAt: pushedAt ?? DateTime.utc(2026, 12, 10),
  );
}

void main() {
  group('BetaSampler', () {
    test('samples within [0, 1] and reflects alpha/beta mean', () {
      final rng = Random(42);
      var sumHigh = 0.0;
      var sumLow = 0.0;
      for (var i = 0; i < 200; i++) {
        final h = BetaSampler.sample(15, 2, rng);
        final l = BetaSampler.sample(2, 15, rng);
        expect(h, inInclusiveRange(0.0, 1.0));
        expect(l, inInclusiveRange(0.0, 1.0));
        sumHigh += h;
        sumLow += l;
      }
      expect(sumHigh / 200, greaterThan(0.75));
      expect(sumLow / 200, lessThan(0.25));
    });
  });

  group('ForYouEngine', () {
    test('records positive & negative signals, updates seenIds, and supports undo',
        () {
      final now = DateTime.utc(2026, 12, 18);
      var profile = const ForYouProfile();
      final likedRepo = _repo(10, lang: 'Rust', topics: const ['cli', 'wasm']);
      final skippedRepo =
          _repo(20, owner: 'spammer', lang: 'PHP', topics: const ['cms']);

      profile = ForYouEngine.recordFeedback(
        profile,
        likedRepo,
        FeedbackSignal.star,
        now: now,
      );
      expect(profile.topicArms['wasm']!.alpha, greaterThan(1.5));
      expect(profile.languageArms['rust']!.alpha, greaterThan(1.5));
      expect(profile.seenIds.containsKey(10), isTrue);
      expect(profile.recentLikes.first.fullName, likedRepo.fullName);

      profile = ForYouEngine.recordFeedback(
        profile,
        skippedRepo,
        FeedbackSignal.skipFast,
        now: now,
      );
      expect(profile.topicArms['cms']!.beta, greaterThan(1.5));
      expect(profile.dislikedOwners['spammer'], 1);
      expect(profile.seenIds.containsKey(20), isTrue);

      profile = ForYouEngine.undoSeen(profile, 20);
      expect(profile.seenIds.containsKey(20), isFalse);

      // Round-trip JSON persistence
      final decoded = ForYouProfile.fromJson(profile.toJson());
      expect(decoded.topicArms['wasm']!.alpha, closeTo(profile.topicArms['wasm']!.alpha, 0.01));
      expect(decoded.dislikedOwners['spammer'], 1);
    });

    test('prunes expired seenIds older than 90 days', () {
      final now = DateTime.utc(2026, 12, 18);
      final oldMs =
          now.subtract(const Duration(days: 95)).millisecondsSinceEpoch;
      final freshMs =
          now.subtract(const Duration(days: 5)).millisecondsSinceEpoch;

      final pruned = ForYouEngine.pruneSeenIds(
        {1: oldMs, 2: freshMs},
        now: now,
      );
      expect(pruned.containsKey(1), isFalse);
      expect(pruned.containsKey(2), isTrue);
    });

    test('selects niche repos (100..5000 stars) first as co-star seeds', () {
      final seeds = ForYouEngine.selectCoStarSeeds([
        _repo(1, stars: 80000),
        _repo(2, stars: 900),
        _repo(3, stars: 3200),
        _repo(4, stars: 25000),
      ]);
      expect(seeds.map((r) => r.id).toList(), [2, 3]);
    });

    test('ranks candidates with CoStar boost, filters seen/archived, and diversifies via MMR',
        () {
      final now = DateTime.utc(2026, 12, 18);
      final profile = ForYouProfile(
        topicArms: const {
          'cli': BanditArm(alpha: 12, beta: 1),
          'tui': BanditArm(alpha: 10, beta: 1),
          'shader': BanditArm(alpha: 1, beta: 1),
        },
        languageArms: const {
          'rust': BanditArm(alpha: 10, beta: 1),
          'go': BanditArm(alpha: 6, beta: 1),
        },
        seenIds: {99: now.millisecondsSinceEpoch},
        coStarScores: const {3: 4},
      );

      final candidates = [
        _repo(1, owner: 'a', lang: 'Rust', topics: const ['cli', 'tui']),
        _repo(2, owner: 'a', lang: 'Rust', topics: const ['cli', 'tui']),
        _repo(3, owner: 'b', lang: 'Go', topics: const ['cli']), // co-star boost!
        _repo(4, owner: 'c', lang: 'Zig', topics: const ['shader']),
        _repo(99, owner: 'd', lang: 'Rust', topics: const ['cli']), // seen -> excluded
        _repo(100, owner: 'e', lang: 'Rust', archived: true), // archived -> excluded
      ];

      final ranked = ForYouEngine.rankCandidates(
        candidates,
        profile,
        starredIds: const {},
        random: Random(7),
        now: now,
      );

      expect(ranked.map((r) => r.id), isNot(contains(99)));
      expect(ranked.map((r) => r.id), isNot(contains(100)));
      expect(ranked.length, 4);
      // Co-starred repo 3 should be ranked in top 2
      expect(ranked.take(2).map((r) => r.id), contains(3));
      // MMR should avoid placing identical Rust/owner 'a' repos 1 and 2 back-to-back at [0, 1]
      expect(ranked[0].ownerLogin == 'a' && ranked[1].ownerLogin == 'a', isFalse);
    });

    test('buildForYouQueries includes freshness filter and archived:false', () {
      final profile = ForYouEngine.seedFromVaultAndTags(
        const ForYouProfile(),
        vaultRepos: [_repo(1, lang: 'Rust', topics: const ['neovim'])],
        chaosTags: const ['cli', 'ai'],
      );
      final queries = ForYouEngine.buildForYouQueries(
        profile,
        const ['cli', 'ai'],
        random: Random(12),
        now: DateTime.utc(2026, 12, 18),
      );
      expect(queries.length, 2);
      for (final q in queries) {
        expect(q.query, contains('pushed:>2026-06-18'));
        expect(q.query, contains('archived:false'));
      }
    });
  });
}
