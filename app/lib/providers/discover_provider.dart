import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/api/fallback_repos.dart';
import 'package:gitswipe/core/api/github_api_client.dart';
import 'package:gitswipe/core/domain/search_query_builder.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/models/swipe_action.dart';
import 'package:gitswipe/core/recommendation/for_you_engine.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/providers/chaos_tags_provider.dart';
import 'package:gitswipe/providers/for_you_profile_provider.dart';
import 'package:gitswipe/providers/settings_provider.dart';
import 'package:gitswipe/providers/vault_provider.dart';

enum DiscoverMode { trending, forYou, search }

@immutable
class DiscoverState {
  const DiscoverState({
    this.mode = DiscoverMode.trending,
    this.repos = const [],
    this.currentIndex = 0,
    this.page = 1,
    this.isLoading = false,
    this.isDemoMode = false,
    this.lastSearchQuery = '',
    this.errorMessage,
    this.readmeCache = const {},
    this.swipeHistory = const [],
    this.undoAnimationToken = 0,
  });

  final DiscoverMode mode;
  final List<GitHubRepo> repos;
  final int currentIndex;
  final int page;
  final bool isLoading;
  final bool isDemoMode;
  final String lastSearchQuery;
  final String? errorMessage;
  final Map<int, String> readmeCache;
  final List<SwipeAction> swipeHistory;
  final int undoAnimationToken;

  GitHubRepo? get currentRepo =>
      currentIndex >= 0 && currentIndex < repos.length
          ? repos[currentIndex]
          : null;

  bool get canUndo => swipeHistory.isNotEmpty;

  DiscoverState copyWith({
    DiscoverMode? mode,
    List<GitHubRepo>? repos,
    int? currentIndex,
    int? page,
    bool? isLoading,
    bool? isDemoMode,
    String? lastSearchQuery,
    String? errorMessage,
    bool clearError = false,
    Map<int, String>? readmeCache,
    List<SwipeAction>? swipeHistory,
    int? undoAnimationToken,
  }) {
    return DiscoverState(
      mode: mode ?? this.mode,
      repos: repos ?? this.repos,
      currentIndex: currentIndex ?? this.currentIndex,
      page: page ?? this.page,
      isLoading: isLoading ?? this.isLoading,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      lastSearchQuery: lastSearchQuery ?? this.lastSearchQuery,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      readmeCache: readmeCache ?? this.readmeCache,
      swipeHistory: swipeHistory ?? this.swipeHistory,
      undoAnimationToken: undoAnimationToken ?? this.undoAnimationToken,
    );
  }
}

class DiscoverNotifier extends StateNotifier<DiscoverState> {
  DiscoverNotifier(this._ref) : super(const DiscoverState());

  final Ref _ref;
  final Set<int> _fetchingReadmeIds = {};
  DateTime _cardShownAt = DateTime.now();

  Future<void> loadFeed({
    DiscoverMode? mode,
    bool reset = true,
  }) async {
    final targetMode = mode ?? state.mode;
    if (state.isLoading && !reset) return;

    final nextPage = reset ? 1 : state.page;
    state = state.copyWith(
      mode: targetMode,
      repos: reset ? const [] : state.repos,
      currentIndex: reset ? 0 : state.currentIndex,
      page: nextPage,
      isLoading: true,
      isDemoMode: reset ? false : state.isDemoMode,
      clearError: true,
    );

    try {
      final token = _ref.read(settingsProvider).githubToken;
      final starredIds = _ref.read(vaultProvider).starredIds;
      final existingIds = state.repos.map((r) => r.id).toSet();
      List<GitHubRepo> nextBatch;

      if (targetMode == DiscoverMode.forYou) {
        nextBatch = await _fetchForYouBatch(
          token: token,
          page: nextPage,
          starredIds: starredIds,
          existingIds: existingIds,
        );
      } else {
        final params = SearchQueryBuilder.buildTrendingParams();
        final fetched = await _ref.read(githubApiProvider).searchRepositories(
              query: params.query,
              sort: params.sort,
              perPage: 30,
              page: nextPage,
              token: token,
            );
        nextBatch = fetched
            .where((r) =>
                !r.archived &&
                !starredIds.contains(r.id) &&
                !existingIds.contains(r.id))
            .toList();
      }

      var merged = [...state.repos, ...nextBatch];
      var demo = state.isDemoMode;
      if (merged.isEmpty) {
        merged = List<GitHubRepo>.from(kFallbackRepos);
        demo = true;
      }

      state = state.copyWith(
        repos: merged,
        isLoading: false,
        isDemoMode: demo,
      );
      _cardShownAt = DateTime.now();
      _prefetchCurrentAndNext();
    } on GitHubRateLimitException {
      if (state.repos.isEmpty) {
        state = state.copyWith(
          repos: List<GitHubRepo>.from(kFallbackRepos),
          isLoading: false,
          isDemoMode: true,
          errorMessage:
              'Mode Démo (Limite API GitHub) — Ajoutez un token dans Paramètres',
        );
        _cardShownAt = DateTime.now();
        _prefetchCurrentAndNext();
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Limite API GitHub atteinte. Ajoutez un token.',
        );
      }
    } catch (_) {
      if (state.repos.isEmpty) {
        state = state.copyWith(
          repos: List<GitHubRepo>.from(kFallbackRepos),
          isLoading: false,
          isDemoMode: true,
          errorMessage: 'Mode Démo hors-ligne — Vérifiez votre connexion',
        );
        _cardShownAt = DateTime.now();
        _prefetchCurrentAndNext();
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Erreur réseau lors du chargement',
        );
      }
    }
  }

  Future<List<GitHubRepo>> _fetchForYouBatch({
    required String token,
    required int page,
    required Set<int> starredIds,
    required Set<int> existingIds,
  }) async {
    final vaultRepos = _ref.read(vaultProvider).items;
    final tags = _ref.read(chaosTagsProvider).tags;
    final profileNotifier = _ref.read(forYouProfileProvider.notifier);

    await profileNotifier.seedFromVaultAndTags(
      vaultRepos: vaultRepos,
      chaosTags: tags,
    );

    // Non-blocking Tier 2 (Co-starring) and Tier 3 (Gemini query expansion)
    profileNotifier.refreshCoStarringInBackground(vaultRepos);
    profileNotifier.refreshGeminiQueriesInBackground(tags);

    final profile = _ref.read(forYouProfileProvider);
    final queries = ForYouEngine.buildForYouQueries(profile, tags);
    final api = _ref.read(githubApiProvider);

    final candidates = <GitHubRepo>[
      ...profile.coStarCandidates,
    ];

    for (final q in queries) {
      final fetched = await api.searchRepositories(
        query: q.query,
        sort: q.sort,
        perPage: 25,
        page: page,
        token: token,
      );
      candidates.addAll(fetched);
    }

    final ranked = ForYouEngine.rankCandidates(
      candidates,
      profile,
      starredIds: {...starredIds, ...existingIds},
    );
    return ranked;
  }

  Future<void> executeSearch(String rawQuery) async {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return;

    state = state.copyWith(
      mode: DiscoverMode.search,
      lastSearchQuery: trimmed,
      repos: const [],
      currentIndex: 0,
      page: 1,
      isLoading: true,
      isDemoMode: false,
      clearError: true,
    );

    final token = _ref.read(settingsProvider).githubToken;
    final api = _ref.read(githubApiProvider);

    try {
      if (SearchQueryBuilder.isDirectRepoQuery(trimmed)) {
        final direct = await api.getRepository(trimmed, token: token);
        if (direct != null) {
          state = state.copyWith(repos: [direct], isLoading: false);
          _cardShownAt = DateTime.now();
          _prefetchCurrentAndNext();
          return;
        }
      }

      final structuredQuery = SearchQueryBuilder.buildSearchQuery(trimmed);
      var results = await api.searchRepositories(
        query: structuredQuery,
        sort: 'stars',
        perPage: 50,
        token: token,
      );

      if (results.isEmpty) {
        results = await api.searchRepositories(
          query: trimmed,
          sort: 'stars',
          perPage: 30,
          token: token,
        );
      }

      if (results.isEmpty) {
        state = state.copyWith(
          repos: const [],
          isLoading: false,
          errorMessage: 'Aucun dépôt trouvé pour "$trimmed".',
        );
        return;
      }

      state = state.copyWith(repos: results, isLoading: false);
      _cardShownAt = DateTime.now();
      _prefetchCurrentAndNext();
    } on GitHubRateLimitException {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Limite API GitHub atteinte. Ajoutez un token.',
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Erreur lors de la recherche.',
      );
    }
  }

  Future<void> swipe(SwipeDirection direction) async {
    final repo = state.currentRepo;
    if (repo == null) return;

    final dwellMs = DateTime.now().difference(_cardShownAt).inMilliseconds;
    final action = SwipeAction(
      index: state.currentIndex,
      direction: direction,
      repo: repo,
    );
    final nextHistory = [...state.swipeHistory, action];
    final nextIndex = state.currentIndex + 1;

    state = state.copyWith(
      currentIndex: nextIndex,
      swipeHistory: nextHistory,
    );
    _cardShownAt = DateTime.now();

    final profileNotifier = _ref.read(forYouProfileProvider.notifier);
    if (direction == SwipeDirection.right) {
      await profileNotifier.recordFeedback(repo, FeedbackSignal.star);
      await _ref.read(vaultProvider.notifier).star(repo);
    } else {
      final signal =
          dwellMs < 2000 ? FeedbackSignal.skipFast : FeedbackSignal.skipSlow;
      await profileNotifier.recordFeedback(repo, signal);
    }

    if (nextIndex >= state.repos.length - 8 &&
        state.mode != DiscoverMode.search) {
      state = state.copyWith(page: state.page + 1);
      await loadFeed(reset: false);
    } else {
      _prefetchCurrentAndNext();
    }
  }

  Future<void> undo() async {
    if (state.swipeHistory.isEmpty) return;
    final last = state.swipeHistory.last;
    final remaining =
        state.swipeHistory.sublist(0, state.swipeHistory.length - 1);

    state = state.copyWith(
      currentIndex: last.index,
      swipeHistory: remaining,
      undoAnimationToken: state.undoAnimationToken + 1,
    );
    _cardShownAt = DateTime.now();

    await _ref.read(forYouProfileProvider.notifier).undoSeen(last.repo.id);
    if (last.direction == SwipeDirection.right) {
      await _ref.read(vaultProvider.notifier).unstar(last.repo);
    }
    _prefetchCurrentAndNext();
  }

  void _prefetchCurrentAndNext() {
    final current = state.currentRepo;
    if (current != null) {
      ensureReadme(current);
    }
    if (state.mode != DiscoverMode.search) {
      for (var i = 1; i <= 3; i++) {
        final idx = state.currentIndex + i;
        if (idx < state.repos.length) {
          ensureReadme(state.repos[idx]);
        }
      }
    }
  }

  Future<void> ensureReadme(GitHubRepo repo) async {
    if (state.readmeCache.containsKey(repo.id) ||
        _fetchingReadmeIds.contains(repo.id)) {
      return;
    }
    _fetchingReadmeIds.add(repo.id);
    try {
      final token = _ref.read(settingsProvider).githubToken;
      final md = await _ref
          .read(githubApiProvider)
          .fetchReadmeMarkdown(repo, token: token);
      if (!mounted) return;
      state = state.copyWith(
        readmeCache: {...state.readmeCache, repo.id: md},
      );
    } finally {
      _fetchingReadmeIds.remove(repo.id);
    }
  }
}

final discoverProvider =
    StateNotifierProvider<DiscoverNotifier, DiscoverState>((ref) {
  return DiscoverNotifier(ref);
});
