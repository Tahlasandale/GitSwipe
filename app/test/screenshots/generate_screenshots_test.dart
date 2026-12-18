import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/api/fallback_repos.dart';
import 'package:gitswipe/core/api/gemini_api_client.dart';
import 'package:gitswipe/core/api/github_api_client.dart';
import 'package:gitswipe/core/domain/repo_file_prioritizer.dart';
import 'package:gitswipe/core/models/app_settings.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';
import 'package:gitswipe/core/storage/atomic_json_store.dart';
import 'package:gitswipe/core/storage/secret_store.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/screens/home_shell.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

class _DemoGitHubApi implements GitHubApiClient {
  @override
  Future<List<GitHubRepo>> searchRepositories({
    required String query,
    String sort = 'stars',
    int perPage = 30,
    int page = 1,
    String? token,
  }) async =>
      kFallbackRepos;

  @override
  Future<GitHubRepo?> getRepository(String fullName, {String? token}) async =>
      kFallbackRepos.first;

  @override
  Future<List<GitHubRepo>> getUserStarred({
    required String token,
    int perPage = 100,
  }) async =>
      kFallbackRepos.take(4).toList();

  @override
  Future<bool> starRepository(GitHubRepo repo, {required String token}) async =>
      true;

  @override
  Future<bool> unstarRepository(GitHubRepo repo,
          {required String token}) async =>
      true;

  @override
  Future<String> fetchReadmeMarkdown(GitHubRepo repo, {String? token}) async =>
      '''
# ${repo.name}

> ${repo.description ?? ''}

## Points clés

- **Architecture modulaire** rapide et sans dépendance superflue
- **Open Source** et compatible multi-plateformes
- Interface fluide pensée pour les développeurs

```bash
git clone ${repo.htmlUrl}.git
cd ${repo.name}
```
''';

  @override
  Future<List<GitTreeEntry>> fetchRepoTree(
    GitHubRepo repo, {
    String? token,
  }) async =>
      const [
        GitTreeEntry(path: 'README.md', type: 'blob', url: 'blob://readme'),
        GitTreeEntry(path: 'src/main.rs', type: 'blob', url: 'blob://main'),
        GitTreeEntry(path: 'Cargo.toml', type: 'blob', url: 'blob://cargo'),
      ];

  @override
  Future<String> fetchBlobContent(String blobUrl, {String? token}) async =>
      'fn main() { println!("Hello GitSwipe"); }';

  @override
  Future<List<String>> fetchStargazers(
    GitHubRepo repo, {
    required String token,
    int perPage = 10,
  }) async =>
      const [];

  @override
  Future<List<GitHubRepo>> fetchUserPublicStarred(
    String username, {
    required String token,
    int perPage = 20,
  }) async =>
      const [];
}

class _DemoGeminiApi implements GeminiApiClient {
  @override
  Future<List<String>> listModels({required String apiKey}) async =>
      const ['gemini-2.5-flash', 'gemini-2.5-pro'];

  @override
  Future<String> generateContent({
    required String apiKey,
    required String model,
    required String prompt,
  }) async =>
      'Le cœur du projet repose sur `src/main.rs` avec une architecture légère en **Rust** pilotée par `Cargo.toml`.';

  @override
  Future<List<String>> extractProfileTopics({
    required String apiKey,
    required String model,
    required List<GitHubRepo> repos,
  }) async =>
      const ['rust', 'cli', 'wasm', 'tui'];

  @override
  Future<List<ForYouQuerySpec>> suggestForYouQueries({
    required String apiKey,
    required String model,
    required List<RepoSignalSummary> likes,
    required List<RepoSignalSummary> dislikes,
    required List<String> tags,
  }) async =>
      const [];
}

Future<void> _loadFontFamily(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var loadedAny = false;
  for (final path in paths) {
    final file = File(path);
    if (!file.existsSync()) continue;
    final bytes = file.readAsBytesSync();
    loader.addFont(
      Future.value(
        ByteData.view(bytes.buffer, bytes.offsetInBytes, bytes.lengthInBytes),
      ),
    );
    loadedAny = true;
  }
  if (loadedAny) await loader.load();
}

Future<Widget> _buildGoldenApp() async {
  final store = InMemoryJsonStore();
  await store.writeMap(
    'app_settings',
    const AppSettings(animateBackground: false, hapticsEnabled: false).toJson(),
  );
  await store.writeMap('vault', {
    'schemaVersion': 1,
    'items': kFallbackRepos.skip(1).take(4).map((r) => r.toJson()).toList(),
  });

  final secrets = InMemorySecretStore({
    SecretKeys.geminiApiKey: 'AIzaSyDemoKey',
  });

  final baseTheme = GitSwipeTheme.build();
  final goldenTheme = baseTheme.copyWith(
    textTheme: baseTheme.textTheme.apply(fontFamily: 'Roboto'),
    primaryTextTheme: baseTheme.primaryTextTheme.apply(fontFamily: 'Roboto'),
  );

  return ProviderScope(
    overrides: [
      jsonStoreProvider.overrideWithValue(store),
      secretStoreProvider.overrideWithValue(secrets),
      githubApiProvider.overrideWithValue(_DemoGitHubApi()),
      geminiApiProvider.overrideWithValue(_DemoGeminiApi()),
    ],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: goldenTheme,
      home: const HomeShell(
        autoBoot: true,
        loadNetworkImages: false,
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFontFamily('Roboto', [
      'test/assets/fonts/Roboto-Regular.ttf',
      'test/assets/fonts/Roboto-Medium.ttf',
      'test/assets/fonts/Roboto-Bold.ttf',
    ]);
    await _loadFontFamily('Inter', [
      'test/assets/fonts/Roboto-Regular.ttf',
      'test/assets/fonts/Roboto-Medium.ttf',
      'test/assets/fonts/Roboto-Bold.ttf',
    ]);
    await _loadFontFamily('monospace', [
      'test/assets/fonts/Roboto-Regular.ttf',
    ]);
    await _loadFontFamily('MaterialIcons', [
      'test/assets/fonts/MaterialIcons-Regular.otf',
    ]);
  });

  testWidgets('Generate GitSwipe golden screenshots', (tester) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await _buildGoldenApp();
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    // 1. Discover screen
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/screenshots/discover.png'),
    );

    // 2. Chaos Matrix sheet
    await tester.tap(find.byKey(const Key('nav_interests')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/screenshots/chaos_matrix.png'),
    );
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();

    // 3. Vault screen
    await tester.tap(find.byKey(const Key('nav_vault')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/screenshots/vault.png'),
    );

    // 4. Settings screen
    await tester.tap(find.byKey(const Key('nav_settings')));
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../../docs/screenshots/settings.png'),
    );
  });
}
