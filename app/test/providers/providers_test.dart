import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/api/fallback_repos.dart';
import 'package:gitswipe/core/api/gemini_api_client.dart';
import 'package:gitswipe/core/api/github_api_client.dart';
import 'package:gitswipe/core/domain/repo_file_prioritizer.dart';
import 'package:gitswipe/core/models/chat_message.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/models/swipe_action.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';
import 'package:gitswipe/core/storage/atomic_json_store.dart';
import 'package:gitswipe/core/storage/secret_store.dart';
import 'package:gitswipe/providers/analyzer_provider.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/providers/chaos_tags_provider.dart';
import 'package:gitswipe/providers/discover_provider.dart';
import 'package:gitswipe/providers/for_you_profile_provider.dart';
import 'package:gitswipe/providers/settings_provider.dart';
import 'package:gitswipe/providers/vault_provider.dart';

class FakeGitHubApiClient implements GitHubApiClient {
  bool throwRateLimit = false;
  List<GitHubRepo> searchResults = [];
  List<GitHubRepo> starredRepos = [];
  int starCalls = 0;
  int unstarCalls = 0;
  final List<int> readmeRequestedIds = [];

  @override
  Future<List<GitHubRepo>> searchRepositories({
    required String query,
    String sort = 'stars',
    int perPage = 30,
    int page = 1,
    String? token,
  }) async {
    if (throwRateLimit) throw const GitHubRateLimitException();
    return searchResults;
  }

  @override
  Future<GitHubRepo?> getRepository(String fullName, {String? token}) async {
    if (fullName == 'astral-sh/uv') return kFallbackRepos[2];
    return null;
  }

  @override
  Future<List<GitHubRepo>> getUserStarred({
    required String token,
    int perPage = 100,
  }) async =>
      starredRepos;

  @override
  Future<bool> starRepository(GitHubRepo repo, {required String token}) async {
    starCalls++;
    starredRepos = [repo, ...starredRepos];
    return true;
  }

  @override
  Future<bool> unstarRepository(GitHubRepo repo,
      {required String token}) async {
    unstarCalls++;
    starredRepos = starredRepos.where((r) => r.id != repo.id).toList();
    return true;
  }

  @override
  Future<String> fetchReadmeMarkdown(GitHubRepo repo, {String? token}) async {
    readmeRequestedIds.add(repo.id);
    return '# ${repo.name}\n\nReadme content for ${repo.fullName}';
  }

  @override
  Future<List<GitTreeEntry>> fetchRepoTree(
    GitHubRepo repo, {
    String? token,
  }) async {
    return const [
      GitTreeEntry(path: 'README.md', type: 'blob', url: 'blob://readme'),
      GitTreeEntry(path: 'lib/main.dart', type: 'blob', url: 'blob://main'),
    ];
  }

  @override
  Future<String> fetchBlobContent(String blobUrl, {String? token}) async {
    return 'content of $blobUrl';
  }

  @override
  Future<List<String>> fetchStargazers(
    GitHubRepo repo, {
    required String token,
    int perPage = 10,
  }) async =>
      const ['dev_a', 'dev_b'];

  @override
  Future<List<GitHubRepo>> fetchUserPublicStarred(
    String username, {
    required String token,
    int perPage = 20,
  }) async =>
      [kFallbackRepos[3], kFallbackRepos[4]];
}

class FakeGeminiApiClient implements GeminiApiClient {
  bool failTopics = false;

  @override
  Future<List<String>> listModels({required String apiKey}) async {
    return ['gemini-2.5-flash', 'gemini-2.5-pro'];
  }

  @override
  Future<String> generateContent({
    required String apiKey,
    required String model,
    required String prompt,
  }) async {
    return 'Réponse technique pour `$model`';
  }

  @override
  Future<List<String>> extractProfileTopics({
    required String apiKey,
    required String model,
    required List<GitHubRepo> repos,
  }) async {
    if (failTopics) throw Exception('boom');
    return ['wasm', 'neovim'];
  }

  @override
  Future<List<ForYouQuerySpec>> suggestForYouQueries({
    required String apiKey,
    required String model,
    required List<RepoSignalSummary> likes,
    required List<RepoSignalSummary> dislikes,
    required List<String> tags,
  }) async =>
      const [
        ForYouQuerySpec(topic: 'tui', language: 'rust', starsRange: '100..3000'),
      ];
}

void main() {
  late InMemoryJsonStore jsonStore;
  late InMemorySecretStore secretStore;
  late FakeGitHubApiClient fakeGithub;
  late FakeGeminiApiClient fakeGemini;
  late ProviderContainer container;

  setUp(() {
    jsonStore = InMemoryJsonStore();
    secretStore = InMemorySecretStore();
    fakeGithub = FakeGitHubApiClient()
      ..searchResults = List<GitHubRepo>.from(kFallbackRepos);
    fakeGemini = FakeGeminiApiClient();

    container = ProviderContainer(
      overrides: [
        jsonStoreProvider.overrideWithValue(jsonStore),
        secretStoreProvider.overrideWithValue(secretStore),
        githubApiProvider.overrideWithValue(fakeGithub),
        geminiApiProvider.overrideWithValue(fakeGemini),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('SettingsNotifier saves secrets securely and loads models', () async {
    final notifier = container.read(settingsProvider.notifier);
    await notifier.load();
    await notifier.saveConfig(
      githubToken: 'ghp_abc',
      geminiApiKey: 'AIza_123',
      geminiModel: 'gemini-2.5-pro',
    );

    final s = container.read(settingsProvider);
    expect(s.hasGitHubToken, isTrue);
    expect(s.hasGeminiKey, isTrue);
    expect(await secretStore.read(SecretKeys.githubToken), 'ghp_abc');
    expect(await secretStore.read(SecretKeys.geminiApiKey), 'AIza_123');

    final models = await notifier.loadGeminiModels('AIza_123');
    expect(models, contains('gemini-2.5-flash'));

    await notifier.factoryReset();
    expect(container.read(settingsProvider).hasGitHubToken, isFalse);
  });

  test('ChaosTagsNotifier scans with Gemini and falls back to offline extractor',
      () async {
    final chaos = container.read(chaosTagsProvider.notifier);
    await chaos.load();
    expect(await chaos.addTag('docker'), isTrue);
    expect(await chaos.addTag('docker'), isFalse); // no duplicate

    // Offline scan (no Gemini key yet)
    final addedOffline =
        await chaos.scanProfile(sourceRepos: kFallbackRepos.take(4).toList());
    expect(addedOffline, greaterThan(0));

    // Gemini scan
    await container
        .read(settingsProvider.notifier)
        .saveConfig(geminiApiKey: 'AIza_ok');
    final addedAi = await chaos.scanProfile(sourceRepos: kFallbackRepos);
    expect(addedAi, greaterThanOrEqualTo(1));
    expect(container.read(chaosTagsProvider).tags, contains('wasm'));
  });

  test('DiscoverNotifier swipes, stars, undoes (with unstar), and handles 403',
      () async {
    await container.read(settingsProvider.notifier).load();
    await container.read(vaultProvider.notifier).load();

    final discover = container.read(discoverProvider.notifier);
    await discover.loadFeed(mode: DiscoverMode.trending);

    final firstRepo = container.read(discoverProvider).currentRepo!;
    expect(firstRepo.id, kFallbackRepos.first.id);

    // Swipe right -> stars in local vault
    await discover.swipe(SwipeDirection.right);
    expect(container.read(vaultProvider).starredIds, contains(firstRepo.id));
    expect(container.read(discoverProvider).currentIndex, 1);

    // Undo -> returns to index 0 and unstars
    await discover.undo();
    expect(container.read(discoverProvider).currentIndex, 0);
    expect(
      container.read(vaultProvider).starredIds,
      isNot(contains(firstRepo.id)),
    );

    // Direct owner/repo search
    await discover.executeSearch('astral-sh/uv');
    expect(container.read(discoverProvider).currentRepo?.fullName, 'astral-sh/uv');

    // Rate limit 403 fallback to demo mode
    fakeGithub.throwRateLimit = true;
    await discover.loadFeed(mode: DiscoverMode.trending, reset: true);
    expect(container.read(discoverProvider).isDemoMode, isTrue);
    expect(container.read(discoverProvider).repos, isNotEmpty);
  });

  test('AnalyzerNotifier ingests tree/blobs and exchanges chat messages',
      () async {
    await container
        .read(settingsProvider.notifier)
        .saveConfig(geminiApiKey: 'AIza_ok');
    final analyzer = container.read(analyzerProvider.notifier);

    await analyzer.openRepo(kFallbackRepos.first);
    final afterOpen = container.read(analyzerProvider);
    expect(afterOpen.isIngesting, isFalse);
    expect(afterOpen.repoContext, contains('README.md'));
    expect(afterOpen.repoContext, contains('lib/main.dart'));

    await analyzer.sendMessage('Comment fonctionne ce projet ?');
    final afterChat = container.read(analyzerProvider);
    expect(
      afterChat.messages.where((m) => m.role == ChatRole.user).length,
      1,
    );
    expect(
      afterChat.messages.last.text,
      contains('Réponse technique'),
    );
  });

  test('ForYou mode runs 3-tier pipeline, Co-starring, and resets cleanly',
      () async {
    await container.read(settingsProvider.notifier).saveConfig(
          githubToken: 'ghp_test',
          geminiApiKey: 'AIza_test',
        );
    await container.read(vaultProvider.notifier).star(kFallbackRepos[3]);

    final discover = container.read(discoverProvider.notifier);
    await discover.loadFeed(mode: DiscoverMode.forYou, reset: true);
    expect(container.read(discoverProvider).mode, DiscoverMode.forYou);
    expect(container.read(discoverProvider).repos, isNotEmpty);

    // Swipe left updates seenIds and profile
    final shown = container.read(discoverProvider).currentRepo!;
    await discover.swipe(SwipeDirection.left);
    expect(
      container.read(forYouProfileProvider).seenIds.containsKey(shown.id),
      isTrue,
    );

    // Reset For You profile clears seenIds without touching secrets or vault
    await container.read(forYouProfileProvider.notifier).resetProfile();
    expect(container.read(forYouProfileProvider).seenIds, isEmpty);
    expect(container.read(settingsProvider).hasGitHubToken, isTrue);
  });
}
