import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/api/fallback_repos.dart';
import 'package:gitswipe/core/api/github_api_client.dart';
import 'package:gitswipe/core/domain/search_query_builder.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/models/swipe_action.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/providers/chaos_tags_provider.dart';
import 'package:gitswipe/providers/settings_provider.dart';
import 'package:gitswipe/providers/vault_provider.dart';

enum DiscoverMode { trending, random, search }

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
      final tags = _ref.read(chaosTagsProvider).tags;
      final params = targetMode == DiscoverMode.random
          ? SearchQueryBuilder.buildChaosParams(tags)
          : SearchQueryBuilder.buildTrendingParams();

      final fetched = await _ref.read(githubApiProvider).searchRepositories(
            query: params.query,
            sort: params.sort,
            perPage: 30,
            page: nextPage,
            token: token,
          );

      final starredIds = _ref.read(vaultProvider).starredIds;
      final existingIds = state.repos.map((r) => r.id).toSet();
      final filtered = fetched
          .where((r) => !starredIds.contains(r.id) && !existingIds.contains(r.id))
          .toList();

      if (targetMode == DiscoverMode.random) {
        filtered.shuffle(Random());
      }

      var merged = [...state.repos, ...filtered];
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
        _prefetchCurrentAndNext();
      } else {
        state = state.copyWith(
          isLoading: false,
          errorMessage: 'Erreur réseau lors du chargement',
        );
      }
    }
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

    if (direction == SwipeDirection.right) {
      await _ref.read(vaultProvider.notifier).star(repo);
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
