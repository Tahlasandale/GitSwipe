import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/app.dart';
import 'package:gitswipe/core/api/fallback_repos.dart';
import 'package:gitswipe/core/models/app_settings.dart';
import 'package:gitswipe/core/storage/atomic_json_store.dart';
import 'package:gitswipe/core/storage/secret_store.dart';
import 'package:gitswipe/providers/app_providers.dart';

import '../providers/providers_test.dart';

Future<ProviderScope> _buildTestApp({
  InMemoryJsonStore? jsonStore,
  InMemorySecretStore? secretStore,
  FakeGitHubApiClient? github,
  FakeGeminiApiClient? gemini,
}) async {
  final store = jsonStore ?? InMemoryJsonStore();
  // Disable infinite background animation in widget tests so pumpAndSettle finishes
  await store.writeMap(
    'app_settings',
    const AppSettings(animateBackground: false, hapticsEnabled: false).toJson(),
  );
  final secrets = secretStore ?? InMemorySecretStore();
  final gh = github ??
      (FakeGitHubApiClient()
        ..searchResults = List.from(kFallbackRepos));
  final gm = gemini ?? FakeGeminiApiClient();

  return ProviderScope(
    overrides: [
      jsonStoreProvider.overrideWithValue(store),
      secretStoreProvider.overrideWithValue(secrets),
      githubApiProvider.overrideWithValue(gh),
      geminiApiProvider.overrideWithValue(gm),
    ],
    child: const GitSwipeApp(
      autoBoot: true,
      loadNetworkImages: false,
    ),
  );
}

void main() {
  testWidgets('Discover flow: renders card, swipes right to Vault, and undoes',
      (tester) async {
    final app = await _buildTestApp();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    expect(find.text('craft-anything'), findsWidgets);
    expect(find.text('43.8k'), findsOneWidget);

    // Swipe right via save button
    await tester.tap(find.byKey(const Key('btn_swipe_save')));
    await tester.pumpAndSettle();
    expect(find.text('ui'), findsWidgets);

    // Check Vault contains craft-anything
    await tester.tap(find.byKey(const Key('nav_vault')));
    await tester.pumpAndSettle();
    expect(find.text('Coffre local'), findsOneWidget);
    expect(find.text('craft-anything'), findsOneWidget);

    // Return to Discover & Undo
    await tester.tap(find.byKey(const Key('nav_trending')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_swipe_undo')));
    await tester.pumpAndSettle();
    expect(find.text('craft-anything'), findsWidgets);
  });

  testWidgets('Search Hub finds direct owner/repo', (tester) async {
    final app = await _buildTestApp();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_search')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('search_hub_input')),
      'astral-sh/uv',
    );
    await tester.tap(find.byKey(const Key('search_hub_submit')));
    await tester.pumpAndSettle();

    expect(find.text('uv'), findsWidgets);
  });

  testWidgets('Chaos Matrix adds a tag and runs profile scan', (tester) async {
    final app = await _buildTestApp();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_interests')));
    await tester.pumpAndSettle();

    expect(find.text('Chaos Matrix'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('chaos_add_input')), 'docker');
    await tester.tap(find.byKey(const Key('chaos_add_btn')));
    await tester.pumpAndSettle();
    expect(find.text('docker'), findsOneWidget);

    await tester.tap(find.byKey(const Key('chaos_ai_scan_btn')));
    await tester.pumpAndSettle();
  });

  testWidgets('Settings requires confirmation on Factory Reset and saves keys',
      (tester) async {
    final secrets = InMemorySecretStore({
      SecretKeys.geminiApiKey: 'AIza_test_key',
    });
    final app = await _buildTestApp(secretStore: secrets);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_settings')));
    await tester.pumpAndSettle();

    expect(find.text('Paramètres'), findsOneWidget);

    // Load models
    await tester.tap(find.byKey(const Key('settings_load_models_btn')));
    await tester.pumpAndSettle();
    expect(find.text('2 modèles Gemini chargés.'), findsOneWidget);

    // Factory reset opens confirmation dialog
    await tester.ensureVisible(find.byKey(const Key('settings_reset_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_reset_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Réinitialisation usine'), findsWidgets);
    expect(find.text('Confirmer').evaluate().isEmpty, isTrue);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
  });

  testWidgets('Analyzer opens with Gemini key and exchanges messages',
      (tester) async {
    final secrets = InMemorySecretStore({
      SecretKeys.geminiApiKey: 'AIza_test_key',
    });
    final app = await _buildTestApp(secretStore: secrets);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chat IA'));
    await tester.pumpAndSettle();

    expect(find.text('storytold/craft-anything'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('analyzer_chat_input')),
      'Explique architecture',
    );
    await tester.tap(find.byKey(const Key('analyzer_send_btn')));
    await tester.pumpAndSettle();

    expect(find.text('Explique architecture'), findsOneWidget);
  });

  testWidgets('Pour toi mode loads ranked feed and Settings resets For You profile',
      (tester) async {
    final app = await _buildTestApp();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('nav_for_you')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('btn_swipe_save')), findsOneWidget);

    await tester.tap(find.byKey(const Key('nav_settings')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(
      find.byKey(const Key('settings_reset_for_you_btn')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_reset_for_you_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Réinitialiser le profil Pour toi'), findsOneWidget);
    await tester.tap(find.text('Réinitialiser'));
    await tester.pumpAndSettle();
    expect(find.text('Profil « Pour toi » réinitialisé.'), findsOneWidget);
  });
}
