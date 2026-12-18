import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';

abstract class GeminiApiClient {
  Future<List<String>> listModels({required String apiKey});

  Future<String> generateContent({
    required String apiKey,
    required String model,
    required String prompt,
  });

  Future<List<String>> extractProfileTopics({
    required String apiKey,
    required String model,
    required List<GitHubRepo> repos,
  });

  Future<List<ForYouQuerySpec>> suggestForYouQueries({
    required String apiKey,
    required String model,
    required List<RepoSignalSummary> likes,
    required List<RepoSignalSummary> dislikes,
    required List<String> tags,
  });
}

class DioGeminiApiClient implements GeminiApiClient {
  DioGeminiApiClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 45),
                validateStatus: (status) => status != null && status < 500,
              ),
            );

  final Dio _dio;

  @override
  Future<List<String>> listModels({required String apiKey}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      'https://generativelanguage.googleapis.com/v1beta/models?key=${Uri.encodeQueryComponent(apiKey.trim())}',
    );
    if (res.statusCode != 200 || res.data == null) {
      throw Exception('Clé API Gemini invalide (${res.statusCode})');
    }
    final models = (res.data!['models'] as List<dynamic>? ?? const []);
    return models
        .whereType<Map<String, dynamic>>()
        .where((m) {
          final methods =
              (m['supportedGenerationMethods'] as List<dynamic>? ?? const []);
          final name = (m['name'] as String?) ?? '';
          return methods.contains('generateContent') && name.contains('gemini');
        })
        .map((m) => ((m['name'] as String?) ?? '').replaceFirst('models/', ''))
        .where((name) => name.isNotEmpty)
        .toList();
  }

  @override
  Future<String> generateContent({
    required String apiKey,
    required String model,
    required String prompt,
  }) async {
    final res = await _dio.post<Map<String, dynamic>>(
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=${Uri.encodeQueryComponent(apiKey.trim())}',
      data: {
        'contents': [
          {
            'parts': [
              {'text': prompt},
            ],
          },
        ],
      },
      options: Options(headers: {'Content-Type': 'application/json'}),
    );
    if (res.statusCode != 200 || res.data == null) {
      final errMsg =
          (res.data?['error'] as Map<String, dynamic>?)?['message'] as String?;
      throw Exception(errMsg ?? 'Erreur API Gemini (${res.statusCode})');
    }
    final candidates = res.data!['candidates'] as List<dynamic>?;
    final content = candidates?.firstOrNull is Map<String, dynamic>
        ? (candidates!.first as Map<String, dynamic>)['content']
            as Map<String, dynamic>?
        : null;
    final parts = content?['parts'] as List<dynamic>?;
    final text = parts?.firstOrNull is Map<String, dynamic>
        ? (parts!.first as Map<String, dynamic>)['text'] as String?
        : null;
    return text?.trim().isNotEmpty == true ? text!.trim() : 'Aucune réponse.';
  }

  @override
  Future<List<String>> extractProfileTopics({
    required String apiKey,
    required String model,
    required List<GitHubRepo> repos,
  }) async {
    final samples = repos
        .take(30)
        .map((r) => '${r.name}: ${r.description ?? ''}')
        .join('\n');
    final prompt =
        'Analyze these repositories starred or discovered by a developer:\n'
        '$samples\n'
        'Extract 8 high-level technical topics or keywords (single words, lowercase, '
        'e.g. "rust", "neovim", "devops", "wasm", "tailwind"). '
        'Return ONLY a raw JSON array of strings: ["topic1", "topic2"].';

    final rawText = await generateContent(
      apiKey: apiKey,
      model: model,
      prompt: prompt,
    );
    final match = RegExp(r'\[[\s\S]*?\]').firstMatch(rawText);
    if (match == null) return const [];
    final decoded = jsonDecode(match.group(0)!);
    if (decoded is List) {
      return decoded.map((e) => e.toString()).toList();
    }
    return const [];
  }

  @override
  Future<List<ForYouQuerySpec>> suggestForYouQueries({
    required String apiKey,
    required String model,
    required List<RepoSignalSummary> likes,
    required List<RepoSignalSummary> dislikes,
    required List<String> tags,
  }) async {
    final likedText = likes
        .take(10)
        .map((r) => '${r.fullName} (${r.language ?? '?'}): ${r.topics.join(', ')}')
        .join('\n');
    final dislikedText = dislikes
        .take(10)
        .map((r) => '${r.fullName} (${r.language ?? '?'}): ${r.topics.join(', ')}')
        .join('\n');

    final prompt =
        'Based on this developer GitHub swipe history:\n'
        'LIKED:\n$likedText\n'
        'SKIPPED:\n$dislikedText\n'
        'INTEREST TAGS: ${tags.take(15).join(', ')}\n'
        'Suggest 4 fresh GitHub search combinations exploring adjacent niches while avoiding skipped patterns. '
        'Return ONLY a raw JSON array of objects: '
        '[{"topic":"lowercase-topic","language":"optional-lang","stars":"100..3000"}]';

    final rawText = await generateContent(
      apiKey: apiKey,
      model: model,
      prompt: prompt,
    );
    final match = RegExp(r'\[[\s\S]*?\]').firstMatch(rawText);
    if (match == null) return const [];
    final decoded = jsonDecode(match.group(0)!);
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(ForYouQuerySpec.fromJson)
          .where((q) => (q.topic?.isNotEmpty == true) || (q.language?.isNotEmpty == true))
          .take(4)
          .toList();
    }
    return const [];
  }
}
