import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/recommendation/for_you_engine.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/providers/settings_provider.dart';

class ForYouProfileNotifier extends StateNotifier<ForYouProfile> {
  ForYouProfileNotifier(this._ref) : super(const ForYouProfile());

  final Ref _ref;
  static const _storeKey = 'for_you_profile';
  bool _isRefreshingCoStar = false;
  bool _isRefreshingGemini = false;

  Future<void> load() async {
    final store = _ref.read(jsonStoreProvider);
    final raw = await store.readMap(_storeKey);
    if (raw != null) {
      state = ForYouProfile.fromJson(raw);
    }
  }

  Future<void> _persist(ForYouProfile next) async {
    final store = _ref.read(jsonStoreProvider);
    await store.writeMap(_storeKey, next.toJson());
  }

  Future<void> seedFromVaultAndTags({
    required List<GitHubRepo> vaultRepos,
    required List<String> chaosTags,
  }) async {
    final seeded = ForYouEngine.seedFromVaultAndTags(
      state,
      vaultRepos: vaultRepos,
      chaosTags: chaosTags,
    );
    state = seeded;
    await _persist(seeded);
  }

  Future<void> recordFeedback(
    GitHubRepo repo,
    FeedbackSignal signal, {
    DateTime? now,
  }) async {
    final updated = ForYouEngine.recordFeedback(state, repo, signal, now: now);
    state = updated;
    await _persist(updated);
  }

  Future<void> undoSeen(int repoId) async {
    final updated = ForYouEngine.undoSeen(state, repoId);
    state = updated;
    await _persist(updated);
  }

  /// Tier 2: Background collaborative filtering via GitHub stargazers (24h cache).
  Future<void> refreshCoStarringInBackground(
    List<GitHubRepo> vaultRepos, {
    DateTime? now,
  }) async {
    final settings = _ref.read(settingsProvider);
    final refDate = (now ?? DateTime.now()).toUtc();
    if (!settings.hasGitHubToken ||
        vaultRepos.isEmpty ||
        _isRefreshingCoStar ||
        state.isCoStarCacheFresh(refDate)) {
      return;
    }

    _isRefreshingCoStar = true;
    try {
      final api = _ref.read(githubApiProvider);
      final token = settings.githubToken;
      final seeds = ForYouEngine.selectCoStarSeeds(vaultRepos);
      if (seeds.isEmpty) return;

      final stargazerLogins = <String>{};
      for (final seed in seeds) {
        final logins = await api.fetchStargazers(seed, token: token, perPage: 5);
        stargazerLogins.addAll(logins);
      }

      final counts = <int, int>{};
      final repoById = <int, GitHubRepo>{};
      final loginsList = stargazerLogins.take(10).toList();

      for (var i = 0; i < loginsList.length; i += 5) {
        final end = (i + 5 < loginsList.length) ? i + 5 : loginsList.length;
        final batch = loginsList.sublist(i, end);
        final results = await Future.wait(
          batch.map((login) async {
            try {
              return await api.fetchUserPublicStarred(
                login,
                token: token,
                perPage: 20,
              );
            } catch (_) {
              return const <GitHubRepo>[];
            }
          }),
        );
        for (final list in results) {
          for (final repo in list) {
            counts[repo.id] = (counts[repo.id] ?? 0) + 1;
            repoById.putIfAbsent(repo.id, () => repo);
          }
        }
      }

      // Keep top co-starred repos (favoring >= 2 co-stargazers)
      final sortedEntries = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final topEntries = sortedEntries.take(30).toList();
      final coStarScores = Map<int, int>.fromEntries(topEntries);
      final coStarCandidates = topEntries
          .map((e) => repoById[e.key])
          .whereType<GitHubRepo>()
          .toList();

      if (!mounted) return;
      final next = state.copyWith(
        coStarScores: coStarScores,
        coStarCandidates: coStarCandidates,
        coStarUpdatedAtMs: refDate.millisecondsSinceEpoch,
      );
      state = next;
      await _persist(next);
    } catch (_) {
      // Non-blocking background enhancement
    } finally {
      _isRefreshingCoStar = false;
    }
  }

  /// Tier 3: Optional Gemini query expansion using recent likes + dislikes (12h cache).
  Future<void> refreshGeminiQueriesInBackground(
    List<String> chaosTags, {
    DateTime? now,
  }) async {
    final settings = _ref.read(settingsProvider);
    final refDate = (now ?? DateTime.now()).toUtc();
    if (!settings.hasGeminiKey ||
        state.totalInteractions < 3 ||
        _isRefreshingGemini ||
        state.isGeminiCacheFresh(refDate)) {
      return;
    }

    _isRefreshingGemini = true;
    try {
      final queries = await _ref.read(geminiApiProvider).suggestForYouQueries(
            apiKey: settings.geminiApiKey,
            model: settings.settings.geminiModel,
            likes: state.recentLikes,
            dislikes: state.recentDislikes,
            tags: chaosTags,
          );
      if (!mounted || queries.isEmpty) return;
      final next = state.copyWith(
        geminiQueries: queries,
        geminiUpdatedAtMs: refDate.millisecondsSinceEpoch,
      );
      state = next;
      await _persist(next);
    } catch (_) {
      // Graceful fallback to Tier 1
    } finally {
      _isRefreshingGemini = false;
    }
  }

  Future<void> resetProfile() async {
    final store = _ref.read(jsonStoreProvider);
    await store.delete(_storeKey);
    state = const ForYouProfile();
  }
}

final forYouProfileProvider =
    StateNotifierProvider<ForYouProfileNotifier, ForYouProfile>((ref) {
  return ForYouProfileNotifier(ref);
});
