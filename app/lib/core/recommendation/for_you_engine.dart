import 'dart:math' as math;

import 'package:gitswipe/core/domain/local_topic_extractor.dart';
import 'package:gitswipe/core/domain/search_query_builder.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/recommendation/beta_sampler.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';

abstract final class ForYouEngine {
  static const double discountFactor = 0.97;
  static const double mmrLambda = 0.75;

  /// Cold-start seeding from existing Chaos tags and Vault/Starred repos.
  static ForYouProfile seedFromVaultAndTags(
    ForYouProfile profile, {
    required List<GitHubRepo> vaultRepos,
    required List<String> chaosTags,
  }) {
    final topics = Map<String, BanditArm>.from(profile.topicArms);
    final languages = Map<String, BanditArm>.from(profile.languageArms);

    for (final raw in chaosTags) {
      final t = LocalTopicExtractor.normalizeTag(raw);
      if (t.isNotEmpty && !topics.containsKey(t)) {
        topics[t] = const BanditArm(alpha: 2.5, beta: 1.0);
      }
    }

    for (final repo in vaultRepos.take(40)) {
      final lang = repo.language?.trim().toLowerCase();
      if (lang != null && lang.isNotEmpty) {
        final existing = languages[lang] ?? const BanditArm(alpha: 1.0, beta: 1.0);
        if (existing.totalTrials < 6.0) {
          languages[lang] = BanditArm(alpha: existing.alpha + 0.5, beta: existing.beta);
        }
      }
      for (final rawTopic in repo.topics.take(5)) {
        final t = LocalTopicExtractor.normalizeTag(rawTopic);
        if (t.isNotEmpty) {
          final existing = topics[t] ?? const BanditArm(alpha: 1.0, beta: 1.0);
          if (existing.totalTrials < 6.0) {
            topics[t] = BanditArm(alpha: existing.alpha + 0.4, beta: existing.beta);
          }
        }
      }
    }

    return profile.copyWith(topicArms: topics, languageArms: languages);
  }

  /// Updates Bayesian Thompson arms, seen_ids, dislikes and recent summaries.
  static ForYouProfile recordFeedback(
    ForYouProfile profile,
    GitHubRepo repo,
    FeedbackSignal signal, {
    DateTime? now,
  }) {
    final timestamp = (now ?? DateTime.now()).toUtc();
    final nowMs = timestamp.millisecondsSinceEpoch;

    double reward = 0.0;
    double penalty = 0.0;
    var markSeen = false;
    var isNegative = false;

    switch (signal) {
      case FeedbackSignal.star:
        reward = 1.0;
        markSeen = true;
      case FeedbackSignal.aiChat:
        reward = 0.8;
      case FeedbackSignal.openRepo:
        reward = 0.5;
      case FeedbackSignal.readmeRead:
        reward = 0.3;
      case FeedbackSignal.skipFast:
        penalty = 1.0;
        markSeen = true;
        isNegative = true;
      case FeedbackSignal.skipSlow:
        penalty = 0.4;
        markSeen = true;
        isNegative = true;
    }

    final topics = Map<String, BanditArm>.from(profile.topicArms);
    final languages = Map<String, BanditArm>.from(profile.languageArms);
    final dislikedOwners = Map<String, int>.from(profile.dislikedOwners);

    final repoTopics = _extractRepoSignals(repo);
    for (final topic in repoTopics) {
      final arm = topics[topic] ?? const BanditArm();
      topics[topic] = arm.updated(
        reward: reward,
        penalty: penalty,
        discount: discountFactor,
      );
    }

    final lang = repo.language?.trim().toLowerCase();
    if (lang != null && lang.isNotEmpty) {
      final arm = languages[lang] ?? const BanditArm();
      languages[lang] = arm.updated(
        reward: reward,
        penalty: penalty,
        discount: discountFactor,
      );
    }

    if (signal == FeedbackSignal.skipFast && repo.ownerLogin.isNotEmpty) {
      final owner = repo.ownerLogin.toLowerCase();
      dislikedOwners[owner] = (dislikedOwners[owner] ?? 0) + 1;
    }

    var seenIds = Map<int, int>.from(profile.seenIds);
    if (markSeen) {
      seenIds[repo.id] = nowMs;
      seenIds = pruneSeenIds(seenIds, now: timestamp);
    }

    var recentLikes = List<RepoSignalSummary>.from(profile.recentLikes);
    var recentDislikes = List<RepoSignalSummary>.from(profile.recentDislikes);
    final summary = RepoSignalSummary.fromRepo(repo);

    if (signal == FeedbackSignal.star || signal == FeedbackSignal.aiChat) {
      recentLikes = [
        summary,
        ...recentLikes.where((e) => e.fullName != summary.fullName),
      ].take(15).toList();
    } else if (isNegative) {
      recentDislikes = [
        summary,
        ...recentDislikes.where((e) => e.fullName != summary.fullName),
      ].take(15).toList();
    }

    return profile.copyWith(
      topicArms: topics,
      languageArms: languages,
      dislikedOwners: dislikedOwners,
      seenIds: seenIds,
      recentLikes: recentLikes,
      recentDislikes: recentDislikes,
    );
  }

  static ForYouProfile undoSeen(ForYouProfile profile, int repoId) {
    if (!profile.seenIds.containsKey(repoId)) return profile;
    final nextSeen = Map<int, int>.from(profile.seenIds)..remove(repoId);
    return profile.copyWith(seenIds: nextSeen);
  }

  static Map<int, int> pruneSeenIds(
    Map<int, int> seenIds, {
    DateTime? now,
  }) {
    final cutoffMs = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch -
        ForYouProfile.seenTtl.inMilliseconds;
    final freshEntries =
        seenIds.entries.where((e) => e.value >= cutoffMs).toList();
    if (freshEntries.length > ForYouProfile.maxSeenEntries) {
      freshEntries.sort((a, b) => b.value.compareTo(a.value));
      return Map<int, int>.fromEntries(
        freshEntries.take(ForYouProfile.maxSeenEntries),
      );
    }
    return Map<int, int>.fromEntries(freshEntries);
  }

  /// Selects up to 2 niche repos (100..5000 stars) from Vault for Co-starring.
  static List<GitHubRepo> selectCoStarSeeds(List<GitHubRepo> vaultRepos) {
    if (vaultRepos.isEmpty) return const [];
    final niche = vaultRepos
        .where((r) => r.stargazersCount >= 100 && r.stargazersCount <= 5000)
        .take(2)
        .toList();
    if (niche.length >= 2) return niche;
    final fallback = vaultRepos
        .where((r) => !niche.any((n) => n.id == r.id))
        .take(2 - niche.length);
    return [...niche, ...fallback];
  }

  /// Generates 2 targeted GitHub Search queries using Thompson Sampling + optional Gemini cache.
  static List<DiscoveryQueryParams> buildForYouQueries(
    ForYouProfile profile,
    List<String> chaosTags, {
    math.Random? random,
    DateTime? now,
  }) {
    final rng = random ?? math.Random();
    final refDate = (now ?? DateTime.now()).toUtc();
    final sixMonthsAgo = DateTime.utc(refDate.year, refDate.month - 6, refDate.day);
    final pushedDate =
        '${sixMonthsAgo.year.toString().padLeft(4, '0')}-${sixMonthsAgo.month.toString().padLeft(2, '0')}-${sixMonthsAgo.day.toString().padLeft(2, '0')}';

    final queries = <DiscoveryQueryParams>[];

    // Query 1: Thompson-sampled top topic + optional Thompson-sampled language
    final topicCandidates = <String>{
      ...profile.topicArms.keys,
      ...chaosTags.map(LocalTopicExtractor.normalizeTag).where((t) => t.isNotEmpty),
    }.toList();

    final pickedTopic = _thompsonPick(topicCandidates, profile.topicArms, rng) ?? 'cli';
    final pickedLang = profile.languageArms.isNotEmpty && rng.nextDouble() < 0.65
        ? _thompsonPick(profile.languageArms.keys.toList(), profile.languageArms, rng)
        : null;

    final topicClause =
        pickedTopic.contains(' ') ? '"$pickedTopic"' : 'topic:$pickedTopic';
    final langClause =
        (pickedLang != null && pickedLang.isNotEmpty) ? 'language:$pickedLang' : '';
    final starsClause = _randomStarsRange(rng);

    queries.add(
      DiscoveryQueryParams(
        query:
            '$topicClause $langClause $starsClause pushed:>$pushedDate archived:false'
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim(),
        sort: rng.nextBool() ? 'stars' : 'updated',
      ),
    );

    // Query 2: Cached Gemini suggestion (Tier 3) OR secondary exploration topic
    if (profile.isGeminiCacheFresh(refDate) && profile.geminiQueries.isNotEmpty) {
      final g = profile.geminiQueries[rng.nextInt(profile.geminiQueries.length)];
      final gTopic = g.topic != null && g.topic!.isNotEmpty
          ? (g.topic!.contains(' ') ? '"${g.topic!}"' : 'topic:${g.topic!}')
          : '';
      final gLang = g.language != null && g.language!.isNotEmpty
          ? 'language:${g.language!}'
          : '';
      final gStars = g.starsRange.startsWith('stars:')
          ? g.starsRange
          : 'stars:${g.starsRange}';
      queries.add(
        DiscoveryQueryParams(
          query: '$gTopic $gLang $gStars pushed:>$pushedDate archived:false'
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim(),
          sort: g.sort,
        ),
      );
    } else {
      final remaining =
          topicCandidates.where((t) => t != pickedTopic).toList();
      final exploreTopic = remaining.isNotEmpty
          ? remaining[rng.nextInt(remaining.length)]
          : pickedTopic;
      final exploreClause =
          exploreTopic.contains(' ') ? '"$exploreTopic"' : exploreTopic;
      queries.add(
        DiscoveryQueryParams(
          query:
              '$exploreClause ${_randomStarsRange(rng)} pushed:>$pushedDate archived:false'
                  .replaceAll(RegExp(r'\s+'), ' ')
                  .trim(),
          sort: 'updated',
        ),
      );
    }

    return queries;
  }

  /// Scores candidates with multi-criteria formula and re-ranks with MMR + ~17% wildcards.
  static List<GitHubRepo> rankCandidates(
    List<GitHubRepo> candidates,
    ForYouProfile profile, {
    Set<int> starredIds = const {},
    math.Random? random,
    DateTime? now,
  }) {
    final rng = random ?? math.Random();
    final refDate = (now ?? DateTime.now()).toUtc();
    final activeSeen = pruneSeenIds(profile.seenIds, now: refDate);

    // Deduplicate and filter starred / seen / archived
    final uniqueById = <int, GitHubRepo>{};
    for (final repo in candidates) {
      if (repo.archived) continue;
      if (starredIds.contains(repo.id)) continue;
      if (activeSeen.containsKey(repo.id)) continue;
      uniqueById.putIfAbsent(repo.id, () => repo);
    }

    final pool = uniqueById.values.toList();
    if (pool.length <= 1) return pool;

    // Precompute Thompson sample scores per arm for this ranking pass
    final topicSampleCache = <String, double>{};
    double sampleTopic(String t) => topicSampleCache.putIfAbsent(
          t,
          () => BetaSampler.sample(
            profile.topicArms[t]?.alpha ?? 1.0,
            profile.topicArms[t]?.beta ?? 1.0,
            rng,
          ),
        );

    final langSampleCache = <String, double>{};
    double sampleLang(String l) => langSampleCache.putIfAbsent(
          l,
          () => BetaSampler.sample(
            profile.languageArms[l]?.alpha ?? 1.0,
            profile.languageArms[l]?.beta ?? 1.0,
            rng,
          ),
        );

    final relevance = <int, double>{};
    final novelty = <int, double>{};

    for (final repo in pool) {
      final signals = _extractRepoSignals(repo);
      final topicScore = signals.isEmpty
          ? 0.5
          : signals.map(sampleTopic).reduce((a, b) => a + b) / signals.length;

      final lang = repo.language?.trim().toLowerCase();
      final langScore =
          (lang != null && lang.isNotEmpty) ? sampleLang(lang) : 0.5;

      final coStarCount = profile.coStarScores[repo.id] ?? 0;
      final coStarScore = coStarCount <= 0
          ? 0.0
          : (math.min(coStarCount, 5) / 5.0);

      final freshness = _freshnessScore(repo.pushedAt ?? repo.updatedAt, refDate);
      final ownerDislikes =
          profile.dislikedOwners[repo.ownerLogin.toLowerCase()] ?? 0;
      final ownerPenalty = math.min(ownerDislikes * 0.25, 0.75);

      relevance[repo.id] = (0.45 * topicScore) +
          (0.25 * langScore) +
          (0.20 * coStarScore) +
          (0.10 * freshness) -
          ownerPenalty;

      // Under-explored arms get higher novelty for wildcard slots
      final avgTrials = signals.isEmpty
          ? 2.0
          : signals
                  .map((t) => profile.topicArms[t]?.totalTrials ?? 2.0)
                  .reduce((a, b) => a + b) /
              signals.length;
      novelty[repo.id] = 1.0 / (1.0 + math.log(1.0 + avgTrials));
    }

    // Greedy MMR selection with 1 wildcard slot every 6 items (~17%)
    final selected = <GitHubRepo>[];
    final remaining = List<GitHubRepo>.from(pool);

    while (remaining.isNotEmpty) {
      final isWildcardSlot =
          selected.isNotEmpty && (selected.length + 1) % 6 == 0;

      GitHubRepo best = remaining.first;
      var bestScore = double.negativeInfinity;

      final window = selected.length > 4
          ? selected.sublist(selected.length - 4)
          : selected;

      for (final candidate in remaining) {
        double maxSim = 0.0;
        for (final prev in window) {
          final sim = _repoSimilarity(candidate, prev);
          if (sim > maxSim) maxSim = sim;
        }

        final score = isWildcardSlot
            ? (0.55 * (novelty[candidate.id] ?? 0.5)) +
                (0.45 * (relevance[candidate.id] ?? 0.0)) -
                (0.35 * maxSim)
            : (mmrLambda * (relevance[candidate.id] ?? 0.0)) -
                ((1.0 - mmrLambda) * maxSim);

        if (score > bestScore) {
          bestScore = score;
          best = candidate;
        }
      }

      selected.add(best);
      remaining.remove(best);
    }

    return selected;
  }

  static double _repoSimilarity(GitHubRepo a, GitHubRepo b) {
    final sameOwner =
        a.ownerLogin.toLowerCase() == b.ownerLogin.toLowerCase() ? 1.0 : 0.0;
    final sameLang = (a.language != null &&
            b.language != null &&
            a.language!.toLowerCase() == b.language!.toLowerCase())
        ? 1.0
        : 0.0;

    final topicsA = _extractRepoSignals(a).toSet();
    final topicsB = _extractRepoSignals(b).toSet();
    double jaccard = 0.0;
    if (topicsA.isNotEmpty && topicsB.isNotEmpty) {
      final inter = topicsA.intersection(topicsB).length;
      final union = topicsA.union(topicsB).length;
      if (union > 0) jaccard = inter / union;
    }

    return (0.50 * sameLang) + (0.35 * jaccard) + (0.15 * sameOwner);
  }

  static double _freshnessScore(DateTime? date, DateTime now) {
    if (date == null) return 0.5;
    final days = now.difference(date.toUtc()).inDays;
    if (days <= 30) return 1.0;
    if (days <= 90) return 0.85;
    if (days <= 180) return 0.65;
    if (days <= 365) return 0.4;
    return 0.2;
  }

  static List<String> _extractRepoSignals(GitHubRepo repo) {
    if (repo.topics.isNotEmpty) {
      return repo.topics
          .map(LocalTopicExtractor.normalizeTag)
          .where((t) => t.isNotEmpty)
          .take(6)
          .toList();
    }
    return LocalTopicExtractor.extract([repo], maxTags: 4);
  }

  static String? _thompsonPick(
    List<String> keys,
    Map<String, BanditArm> arms,
    math.Random rng,
  ) {
    if (keys.isEmpty) return null;
    String? bestKey;
    var bestSample = -1.0;
    for (final key in keys) {
      final arm = arms[key] ?? const BanditArm();
      final draw = BetaSampler.sample(arm.alpha, arm.beta, rng);
      if (draw > bestSample) {
        bestSample = draw;
        bestKey = key;
      }
    }
    return bestKey;
  }

  static String _randomStarsRange(math.Random rng) {
    final r = rng.nextDouble();
    if (r < 0.35) return 'stars:100..800';
    if (r > 0.75) return 'stars:>3000';
    return 'stars:500..4000';
  }
}
