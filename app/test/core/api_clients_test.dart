import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gitswipe/core/api/gemini_api_client.dart';
import 'package:gitswipe/core/api/github_api_client.dart';
import 'package:gitswipe/core/models/github_repo.dart';

class _StubHttpAdapter implements HttpClientAdapter {
  _StubHttpAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);
}

ResponseBody _jsonResponse(Object body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('DioGitHubApiClient', () {
    test('throws GitHubRateLimitException on 403', () async {
      final dio = Dio()
        ..httpClientAdapter = _StubHttpAdapter(
          (_) async => _jsonResponse({'message': 'rate limit'}, statusCode: 403),
        );
      final client = DioGitHubApiClient(dio: dio);

      expect(
        () => client.searchRepositories(query: 'stars:>100'),
        throwsA(isA<GitHubRateLimitException>()),
      );
    });

    test('falls back to raw.githubusercontent.com when API readme fails',
        () async {
      final dio = Dio()
        ..httpClientAdapter = _StubHttpAdapter((options) async {
          if (options.uri.host == 'api.github.com') {
            return _jsonResponse({'message': 'rate limit'}, statusCode: 403);
          }
          return ResponseBody.fromString('# Hello ![img](./a.png)', 200);
        });
      final client = DioGitHubApiClient(dio: dio);
      const repo = GitHubRepo(
        id: 1,
        name: 'demo',
        fullName: 'alice/demo',
        ownerLogin: 'alice',
        ownerAvatarUrl: '',
        htmlUrl: 'https://github.com/alice/demo',
        defaultBranch: 'main',
      );

      final md = await client.fetchReadmeMarkdown(repo);
      expect(
        md,
        contains(
            'https://raw.githubusercontent.com/alice/demo/main/a.png'),
      );
    });

    test('decodes base64 blob content cleanly', () async {
      final encoded = base64Encode(utf8.encode('void main() => print("hi");'));
      final dio = Dio()
        ..httpClientAdapter = _StubHttpAdapter(
          (_) async => _jsonResponse({'content': '$encoded\n'}),
        );
      final client = DioGitHubApiClient(dio: dio);
      final text =
          await client.fetchBlobContent('https://api.github.com/repos/a/b/git/blobs/1');
      expect(text, 'void main() => print("hi");');
    });
  });

  group('DioGeminiApiClient', () {
    test('filters generateContent gemini models and parses topic JSON array',
        () async {
      final dio = Dio()
        ..httpClientAdapter = _StubHttpAdapter((options) async {
          if (options.path.contains('/models?')) {
            return _jsonResponse({
              'models': [
                {
                  'name': 'models/gemini-2.5-flash',
                  'supportedGenerationMethods': ['generateContent'],
                },
                {
                  'name': 'models/embedding-001',
                  'supportedGenerationMethods': ['embedContent'],
                },
              ],
            });
          }
          return _jsonResponse({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'Here you go: ["rust", "flutter", "cli"]'},
                  ],
                },
              },
            ],
          });
        });

      final client = DioGeminiApiClient(dio: dio);
      final models = await client.listModels(apiKey: 'test-key');
      expect(models, ['gemini-2.5-flash']);

      final topics = await client.extractProfileTopics(
        apiKey: 'test-key',
        model: 'gemini-2.5-flash',
        repos: const [
          GitHubRepo(
            id: 1,
            name: 'uv',
            fullName: 'astral-sh/uv',
            ownerLogin: 'astral-sh',
            ownerAvatarUrl: '',
            htmlUrl: '',
            description: 'Rust python tool',
          ),
        ],
      );
      expect(topics, ['rust', 'flutter', 'cli']);
    });
  });
}
