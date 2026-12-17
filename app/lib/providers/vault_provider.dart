import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/providers/settings_provider.dart';

@immutable
class VaultState {
  const VaultState({
    this.items = const [],
    this.isSyncing = false,
    this.isRemote = false,
    this.errorMessage,
  });

  final List<GitHubRepo> items;
  final bool isSyncing;
  final bool isRemote;
  final String? errorMessage;

  Set<int> get starredIds => items.map((r) => r.id).toSet();

  VaultState copyWith({
    List<GitHubRepo>? items,
    bool? isSyncing,
    bool? isRemote,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VaultState(
      items: items ?? this.items,
      isSyncing: isSyncing ?? this.isSyncing,
      isRemote: isRemote ?? this.isRemote,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class VaultNotifier extends StateNotifier<VaultState> {
  VaultNotifier(this._ref) : super(const VaultState());

  final Ref _ref;
  static const _storeKey = 'vault';

  Future<void> load() async {
    final store = _ref.read(jsonStoreProvider);
    final raw = await store.readMap(_storeKey);
    final localItems = (raw?['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(GitHubRepo.fromJson)
        .toList();

    final settings = _ref.read(settingsProvider);
    state = state.copyWith(
      items: localItems,
      isRemote: settings.hasGitHubToken,
    );

    if (settings.hasGitHubToken) {
      await refresh(silent: true);
    }
  }

  Future<void> _persistLocal(
    List<GitHubRepo> items, {
    bool allowEmpty = false,
  }) async {
    final store = _ref.read(jsonStoreProvider);
    await store.writeMap(
      _storeKey,
      {
        'schemaVersion': 1,
        'items': items.map((r) => r.toJson()).toList(),
      },
      nonEmptyListField: 'items',
      allowEmptyOverwrite: allowEmpty,
    );
  }

  Future<void> refresh({bool silent = false}) async {
    final settings = _ref.read(settingsProvider);
    if (!settings.hasGitHubToken) {
      state = state.copyWith(isRemote: false, isSyncing: false);
      return;
    }

    if (!silent) {
      state = state.copyWith(isSyncing: true, clearError: true);
    }

    try {
      final remote = await _ref.read(githubApiProvider).getUserStarred(
            token: settings.githubToken,
          );
      state = state.copyWith(
        items: remote,
        isRemote: true,
        isSyncing: false,
        clearError: true,
      );
      if (remote.isNotEmpty) {
        await _persistLocal(remote);
      }
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        isRemote: true,
        errorMessage: 'Échec de synchronisation GitHub',
      );
    }
  }

  Future<bool> star(GitHubRepo repo) async {
    final settings = _ref.read(settingsProvider);
    final alreadyPresent = state.items.any((r) => r.id == repo.id);
    final nextItems = alreadyPresent ? state.items : [repo, ...state.items];

    if (!settings.hasGitHubToken) {
      state = state.copyWith(items: nextItems, isRemote: false);
      await _persistLocal(nextItems);
      return true;
    }

    final previous = state.items;
    state = state.copyWith(items: nextItems, isRemote: true);
    try {
      final ok = await _ref.read(githubApiProvider).starRepository(
            repo,
            token: settings.githubToken,
          );
      if (ok) {
        await _persistLocal(nextItems);
        return true;
      }
    } catch (_) {
      // Rollback below
    }
    state = state.copyWith(
      items: previous,
      errorMessage: 'Impossible d\'ajouter l\'étoile sur GitHub',
    );
    return false;
  }

  Future<bool> unstar(GitHubRepo repo) async {
    final settings = _ref.read(settingsProvider);
    final nextItems = state.items.where((r) => r.id != repo.id).toList();

    if (!settings.hasGitHubToken) {
      state = state.copyWith(items: nextItems, isRemote: false);
      await _persistLocal(nextItems, allowEmpty: nextItems.isEmpty);
      return true;
    }

    final previous = state.items;
    state = state.copyWith(items: nextItems, isRemote: true);
    try {
      final ok = await _ref.read(githubApiProvider).unstarRepository(
            repo,
            token: settings.githubToken,
          );
      if (ok) {
        await _persistLocal(nextItems, allowEmpty: nextItems.isEmpty);
        return true;
      }
    } catch (_) {
      // Rollback below
    }
    state = state.copyWith(
      items: previous,
      errorMessage: 'Impossible de retirer l\'étoile sur GitHub',
    );
    return false;
  }
}

final vaultProvider = StateNotifierProvider<VaultNotifier, VaultState>((ref) {
  return VaultNotifier(ref);
});
