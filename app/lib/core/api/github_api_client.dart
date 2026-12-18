import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:gitswipe/core/domain/readme_rewriter.dart';
import 'package:gitswipe/core/domain/repo_file_prioritizer.dart';
import 'package:gitswipe/core/models/github_repo.dart';

class GitHubRateLimitException implements Exception {
  const GitHubRateLimitException([this.message = 'Limite API GitHub atteinte']);
  final String message;

  @override
  String toString() => message;
}

abstract class GitHubApiClient {
  Future<List<GitHubRepo>> searchRepositories({
    required String query,
    String sort = 'stars',
    int perPage = 30,
    int page = 1,
    String? token,
  });

  Future<GitHubRepo?> getRepository(String fullName, {String? token});

  Future<List<GitHubRepo>> getUserStarred({
    required String token,
    int perPage = 100,
  });

  Future<bool> starRepository(GitHubRepo repo, {required String token});

  Future<bool> unstarRepository(GitHubRepo repo, {required String token});

  Future<String> fetchReadmeMarkdown(GitHubRepo repo, {String? token});

  Future<List<GitTreeEntry>> fetchRepoTree(GitHubRepo repo, {String? token});

  Future<String> fetchBlobContent(String blobUrl, {String? token});

  Future<List<String>> fetchStargazers(
    GitHubRepo repo, {
    required String token,
    int perPage = 10,
  });

  Future<List<GitHubRepo>> fetchUserPublicStarred(
    String username, {
    required String token,
    int perPage = 20,
  });
}

class DioGitHubApiClient implements GitHubApiClient {
  DioGitHubApiClient({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 15),
                validateStatus: (status) => status != null && status < 500,
              ),
            );

  final Dio _dio;

  Options _authOptions({String? token, Map<String, dynamic>? extraHeaders}) {
    final headers = <String, dynamic>{
      ...?extraHeaders,
      if (token != null && token.trim().isNotEmpty)
        'Authorization': 'token ${token.trim()}',
    };
    return Options(headers: headers);
  }

  @override
  Future<List<GitHubRepo>> searchRepositories({
    required String query,
    String sort = 'stars',
    int perPage = 30,
    int page = 1,
    String? token,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.github.com/search/repositories',
        queryParameters: {
          'q': query,
          'sort': sort,
          'order': 'desc',
          'per_page': perPage,
          'page': page,
        },
        options: _authOptions(token: token),
      );

      if (res.statusCode == 403) {
        throw const GitHubRateLimitException();
      }
      if (res.statusCode != 200 || res.data == null) {
        throw Exception('Erreur GitHub (${res.statusCode})');
      }

      final items = (res.data!['items'] as List<dynamic>? ?? const []);
      return items
          .whereType<Map<String, dynamic>>()
          .map(GitHubRepo.fromJson)
          .toList();
    } on DioException catch (e) {
      if (e.response?.statusCode == 403) {
        throw const GitHubRateLimitException();
      }
      rethrow;
    }
  }

  @override
  Future<GitHubRepo?> getRepository(String fullName, {String? token}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      'https://api.github.com/repos/$fullName',
      options: _authOptions(token: token),
    );
    if (res.statusCode == 403) {
      throw const GitHubRateLimitException();
    }
    if (res.statusCode == 200 && res.data != null) {
      return GitHubRepo.fromJson(res.data!);
    }
    return null;
  }

  @override
  Future<List<GitHubRepo>> getUserStarred({
    required String token,
    int perPage = 100,
  }) async {
    final res = await _dio.get<List<dynamic>>(
      'https://api.github.com/user/starred',
      queryParameters: {'per_page': perPage},
      options: _authOptions(token: token),
    );
    if (res.statusCode == 200 && res.data != null) {
      return res.data!
          .whereType<Map<String, dynamic>>()
          .map(GitHubRepo.fromJson)
          .toList();
    }
    throw Exception('Impossible de synchroniser les stars (${res.statusCode})');
  }

  @override
  Future<bool> starRepository(GitHubRepo repo, {required String token}) async {
    final res = await _dio.put<void>(
      'https://api.github.com/user/starred/${repo.ownerLogin}/${repo.name}',
      options: _authOptions(token: token),
    );
    return res.statusCode == 204;
  }

  @override
  Future<bool> unstarRepository(GitHubRepo repo, {required String token}) async {
    final res = await _dio.delete<void>(
      'https://api.github.com/user/starred/${repo.ownerLogin}/${repo.name}',
      options: _authOptions(token: token),
    );
    return res.statusCode == 204;
  }

  @override
  Future<String> fetchReadmeMarkdown(GitHubRepo repo, {String? token}) async {
    try {
      final res = await _dio.get<String>(
        'https://api.github.com/repos/${repo.ownerLogin}/${repo.name}/readme',
        options: _authOptions(
          token: token,
          extraHeaders: {'Accept': 'application/vnd.github.raw+json'},
        ),
      );
      if (res.statusCode == 200 && res.data != null && res.data!.isNotEmpty) {
        return ReadmeRewriter.rewriteMarkdown(res.data!, repo);
      }
    } catch (_) {
      // Fallback below
    }

    // Secours hors quota API via raw.githubusercontent.com
    try {
      final branch = repo.defaultBranch.isNotEmpty ? repo.defaultBranch : 'main';
      final rawRes = await _dio.get<String>(
        'https://raw.githubusercontent.com/${repo.ownerLogin}/${repo.name}/$branch/README.md',
        options: Options(responseType: ResponseType.plain),
      );
      if (rawRes.statusCode == 200 &&
          rawRes.data != null &&
          rawRes.data!.isNotEmpty) {
        return ReadmeRewriter.rewriteMarkdown(rawRes.data!, repo);
      }
    } catch (_) {
      // Fall through to unavailable message
    }

    return '*README indisponible ou dépôt privé.*';
  }

  @override
  Future<List<GitTreeEntry>> fetchRepoTree(
    GitHubRepo repo, {
    String? token,
  }) async {
    final branch = repo.defaultBranch.isNotEmpty ? repo.defaultBranch : 'main';
    final res = await _dio.get<Map<String, dynamic>>(
      'https://api.github.com/repos/${repo.ownerLogin}/${repo.name}/git/trees/$branch',
      queryParameters: {'recursive': 1},
      options: _authOptions(token: token),
    );
    if (res.statusCode != 200 || res.data == null) {
      throw Exception('Accès à l\'arborescence refusé (${res.statusCode})');
    }
    final tree = (res.data!['tree'] as List<dynamic>? ?? const []);
    return tree
        .whereType<Map<String, dynamic>>()
        .map(GitTreeEntry.fromJson)
        .toList();
  }

  @override
  Future<String> fetchBlobContent(String blobUrl, {String? token}) async {
    final res = await _dio.get<Map<String, dynamic>>(
      blobUrl,
      options: _authOptions(token: token),
    );
    if (res.statusCode != 200 || res.data == null) return '';
    final rawContent = res.data!['content'] as String?;
    if (rawContent == null || rawContent.isEmpty) return '';
    final cleanB64 = rawContent.replaceAll(RegExp(r'\s+'), '');
    if (cleanB64.isEmpty) return '';
    final bytes = base64Decode(cleanB64);
    return utf8.decode(bytes, allowMalformed: true);
  }

  @override
  Future<List<String>> fetchStargazers(
    GitHubRepo repo, {
    required String token,
    int perPage = 10,
  }) async {
    final res = await _dio.get<List<dynamic>>(
      'https://api.github.com/repos/${repo.ownerLogin}/${repo.name}/stargazers',
      queryParameters: {'per_page': perPage},
      options: _authOptions(token: token),
    );
    if (res.statusCode != 200 || res.data == null) return const [];
    return res.data!
        .whereType<Map<String, dynamic>>()
        .map((u) => (u['login'] as String?) ?? '')
        .where((login) => login.isNotEmpty)
        .toList();
  }

  @override
  Future<List<GitHubRepo>> fetchUserPublicStarred(
    String username, {
    required String token,
    int perPage = 20,
  }) async {
    final res = await _dio.get<List<dynamic>>(
      'https://api.github.com/users/$username/starred',
      queryParameters: {'per_page': perPage},
      options: _authOptions(token: token),
    );
    if (res.statusCode != 200 || res.data == null) return const [];
    return res.data!
        .whereType<Map<String, dynamic>>()
        .map(GitHubRepo.fromJson)
        .toList();
  }
}
