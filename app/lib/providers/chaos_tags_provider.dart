import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/domain/local_topic_extractor.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/providers/settings_provider.dart';

@immutable
class ChaosTagsState {
  const ChaosTagsState({
    this.tags = LocalTopicExtractor.defaultChaosTags,
    this.isScanning = false,
  });

  final List<String> tags;
  final bool isScanning;

  ChaosTagsState copyWith({
    List<String>? tags,
    bool? isScanning,
  }) {
    return ChaosTagsState(
      tags: tags ?? this.tags,
      isScanning: isScanning ?? this.isScanning,
    );
  }
}

class ChaosTagsNotifier extends StateNotifier<ChaosTagsState> {
  ChaosTagsNotifier(this._ref) : super(const ChaosTagsState());

  final Ref _ref;
  static const _storeKey = 'chaos_tags';

  Future<void> load() async {
    final store = _ref.read(jsonStoreProvider);
    final raw = await store.readMap(_storeKey);
    if (raw != null && raw['tags'] is List) {
      final loaded = (raw['tags'] as List)
          .map((e) => LocalTopicExtractor.normalizeTag(e.toString()))
          .where((e) => e.isNotEmpty)
          .toList();
      if (loaded.isNotEmpty) {
        state = state.copyWith(tags: loaded);
      }
    }
  }

  Future<void> _persist(List<String> tags, {bool allowEmpty = false}) async {
    final store = _ref.read(jsonStoreProvider);
    await store.writeMap(
      _storeKey,
      {
        'schemaVersion': 1,
        'tags': tags,
      },
      nonEmptyListField: 'tags',
      allowEmptyOverwrite: allowEmpty,
    );
  }

  Future<bool> addTag(String raw) async {
    final normalized = LocalTopicExtractor.normalizeTag(raw);
    if (normalized.isEmpty || state.tags.contains(normalized)) {
      return false;
    }
    final next = [...state.tags, normalized];
    state = state.copyWith(tags: next);
    await _persist(next);
    return true;
  }

  Future<void> removeTag(String tag) async {
    final next = state.tags.where((t) => t != tag).toList();
    state = state.copyWith(tags: next);
    await _persist(next, allowEmpty: next.isEmpty);
  }

  Future<void> resetDefaults() async {
    final defaults = List<String>.from(LocalTopicExtractor.defaultChaosTags);
    state = state.copyWith(tags: defaults);
    await _persist(defaults);
  }

  /// Returns the number of newly added topics.
  Future<int> scanProfile({required List<GitHubRepo> sourceRepos}) async {
    if (sourceRepos.isEmpty) return 0;
    state = state.copyWith(isScanning: true);

    try {
      List<String> extracted = const [];
      final settings = _ref.read(settingsProvider);
      if (settings.hasGeminiKey) {
        try {
          extracted = await _ref.read(geminiApiProvider).extractProfileTopics(
                apiKey: settings.geminiApiKey,
                model: settings.settings.geminiModel,
                repos: sourceRepos,
              );
        } catch (_) {
          // Fallback to local offline extractor below
        }
      }

      if (extracted.isEmpty) {
        extracted = LocalTopicExtractor.extract(sourceRepos);
      }

      final next = List<String>.from(state.tags);
      var added = 0;
      for (final raw in extracted) {
        final t = LocalTopicExtractor.normalizeTag(raw);
        if (t.isNotEmpty && !next.contains(t)) {
          next.add(t);
          added++;
        }
      }

      state = state.copyWith(tags: next, isScanning: false);
      if (added > 0) {
        await _persist(next);
      }
      return added;
    } catch (_) {
      state = state.copyWith(isScanning: false);
      return 0;
    }
  }
}

final chaosTagsProvider =
    StateNotifierProvider<ChaosTagsNotifier, ChaosTagsState>((ref) {
  return ChaosTagsNotifier(ref);
});
