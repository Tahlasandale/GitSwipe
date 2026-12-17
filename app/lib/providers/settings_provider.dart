import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/models/app_settings.dart';
import 'package:gitswipe/core/storage/secret_store.dart';
import 'package:gitswipe/providers/app_providers.dart';

@immutable
class SettingsState {
  const SettingsState({
    this.settings = const AppSettings(),
    this.githubToken = '',
    this.geminiApiKey = '',
    this.availableModels = const [AppSettings.defaultGeminiModel],
    this.isLoadingModels = false,
    this.isLoaded = false,
  });

  final AppSettings settings;
  final String githubToken;
  final String geminiApiKey;
  final List<String> availableModels;
  final bool isLoadingModels;
  final bool isLoaded;

  bool get hasGitHubToken => githubToken.trim().isNotEmpty;
  bool get hasGeminiKey => geminiApiKey.trim().isNotEmpty;

  SettingsState copyWith({
    AppSettings? settings,
    String? githubToken,
    String? geminiApiKey,
    List<String>? availableModels,
    bool? isLoadingModels,
    bool? isLoaded,
  }) {
    return SettingsState(
      settings: settings ?? this.settings,
      githubToken: githubToken ?? this.githubToken,
      geminiApiKey: geminiApiKey ?? this.geminiApiKey,
      availableModels: availableModels ?? this.availableModels,
      isLoadingModels: isLoadingModels ?? this.isLoadingModels,
      isLoaded: isLoaded ?? this.isLoaded,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier(this._ref) : super(const SettingsState());

  final Ref _ref;
  static const _settingsKey = 'app_settings';

  Future<void> load() async {
    final jsonStore = _ref.read(jsonStoreProvider);
    final secretStore = _ref.read(secretStoreProvider);

    final rawMap = await jsonStore.readMap(_settingsKey);
    final settings =
        rawMap != null ? AppSettings.fromJson(rawMap) : const AppSettings();
    final ghToken = (await secretStore.read(SecretKeys.githubToken)) ?? '';
    final geminiKey = (await secretStore.read(SecretKeys.geminiApiKey)) ?? '';

    final models = <String>{
      AppSettings.defaultGeminiModel,
      settings.geminiModel,
    }.toList();

    state = state.copyWith(
      settings: settings,
      githubToken: ghToken,
      geminiApiKey: geminiKey,
      availableModels: models,
      isLoaded: true,
    );
  }

  Future<void> saveConfig({
    String? githubToken,
    String? geminiApiKey,
    String? geminiModel,
    bool? animateBackground,
    bool? hapticsEnabled,
  }) async {
    final jsonStore = _ref.read(jsonStoreProvider);
    final secretStore = _ref.read(secretStoreProvider);

    final nextGh = (githubToken ?? state.githubToken).trim();
    final nextGemini = (geminiApiKey ?? state.geminiApiKey).trim();
    final nextSettings = state.settings.copyWith(
      geminiModel: geminiModel?.trim().isNotEmpty == true
          ? geminiModel!.trim()
          : state.settings.geminiModel,
      animateBackground: animateBackground,
      hapticsEnabled: hapticsEnabled,
    );

    if (nextGh.isEmpty) {
      await secretStore.delete(SecretKeys.githubToken);
    } else {
      await secretStore.write(SecretKeys.githubToken, nextGh);
    }

    if (nextGemini.isEmpty) {
      await secretStore.delete(SecretKeys.geminiApiKey);
    } else {
      await secretStore.write(SecretKeys.geminiApiKey, nextGemini);
    }

    await jsonStore.writeMap(_settingsKey, nextSettings.toJson());

    final nextModels = <String>{
      ...state.availableModels,
      nextSettings.geminiModel,
    }.toList();

    state = state.copyWith(
      settings: nextSettings,
      githubToken: nextGh,
      geminiApiKey: nextGemini,
      availableModels: nextModels,
      isLoaded: true,
    );
  }

  Future<List<String>> loadGeminiModels(String apiKey) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw Exception('Clé API Gemini requise.');
    }
    state = state.copyWith(isLoadingModels: true);
    try {
      final gemini = _ref.read(geminiApiProvider);
      final fetched = await gemini.listModels(apiKey: key);
      final models = fetched.isEmpty
          ? const [AppSettings.defaultGeminiModel]
          : fetched;
      final selectedModel = models.contains(state.settings.geminiModel)
          ? state.settings.geminiModel
          : models.first;
      state = state.copyWith(
        availableModels: models,
        settings: state.settings.copyWith(geminiModel: selectedModel),
        isLoadingModels: false,
      );
      return models;
    } catch (_) {
      state = state.copyWith(isLoadingModels: false);
      rethrow;
    }
  }

  Future<void> factoryReset() async {
    final jsonStore = _ref.read(jsonStoreProvider);
    final secretStore = _ref.read(secretStoreProvider);
    await secretStore.deleteAll();
    await jsonStore.delete(_settingsKey);
    state = const SettingsState(isLoaded: true);
  }
}

final settingsProvider =
    StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier(ref);
});
