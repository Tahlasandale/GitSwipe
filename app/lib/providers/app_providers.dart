import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/api/gemini_api_client.dart';
import 'package:gitswipe/core/api/github_api_client.dart';
import 'package:gitswipe/core/storage/atomic_json_store.dart';
import 'package:gitswipe/core/storage/secret_store.dart';

final jsonStoreProvider = Provider<JsonStore>((ref) {
  return InMemoryJsonStore();
});

final secretStoreProvider = Provider<SecretStore>((ref) {
  return SecureSecretStore();
});

final githubApiProvider = Provider<GitHubApiClient>((ref) {
  return DioGitHubApiClient();
});

final geminiApiProvider = Provider<GeminiApiClient>((ref) {
  return DioGeminiApiClient();
});
