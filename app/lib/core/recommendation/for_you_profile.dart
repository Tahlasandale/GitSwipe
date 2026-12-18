import 'package:flutter/foundation.dart';
import 'package:gitswipe/core/models/github_repo.dart';

enum FeedbackSignal {
  star,
  aiChat,
  openRepo,
  readmeRead,
  skipFast,
  skipSlow,
}

@immutable
class BanditArm {
  const BanditArm({this.alpha = 1.0, this.beta = 1.0});

  final double alpha;
  final double beta;

  double get mean => alpha / (alpha + beta);
  double get totalTrials => alpha + beta;

  BanditArm updated({
    double reward = 0.0,
    double penalty = 0.0,
    double discount = 0.97,
  }) {
    final nextAlpha = (alpha * discount).clamp(1.0, 500.0) + reward;
    final nextBeta = (beta * discount).clamp(1.0, 500.0) + penalty;
    return BanditArm(alpha: nextAlpha, beta: nextBeta);
  }

  factory BanditArm.fromJson(Map<String, dynamic> json) => BanditArm(
        alpha: (json['alpha'] as num?)?.toDouble() ?? 1.0,
        beta: (json['beta'] as num?)?.toDouble() ?? 1.0,
      );

  Map<String, dynamic> toJson() => {
        'alpha': double.parse(alpha.toStringAsFixed(3)),
        'beta': double.parse(beta.toStringAsFixed(3)),
      };
}

@immutable
class RepoSignalSummary {
  const RepoSignalSummary({
    required this.fullName,
    this.language,
    this.topics = const [],
  });

  final String fullName;
  final String? language;
  final List<String> topics;

  factory RepoSignalSummary.fromRepo(GitHubRepo repo) => RepoSignalSummary(
        fullName: repo.fullName,
        language: repo.language,
        topics: repo.topics.take(5).toList(),
      );

  factory RepoSignalSummary.fromJson(Map<String, dynamic> json) =>
      RepoSignalSummary(
        fullName: (json['fullName'] as String?) ?? '',
        language: json['language'] as String?,
        topics: (json['topics'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'language': language,
        'topics': topics,
      };
}

@immutable
class ForYouQuerySpec {
  const ForYouQuerySpec({
    this.topic,
    this.language,
    this.starsRange = 'stars:100..5000',
    this.sort = 'stars',
  });

  final String? topic;
  final String? language;
  final String starsRange;
  final String sort;

  factory ForYouQuerySpec.fromJson(Map<String, dynamic> json) =>
      ForYouQuerySpec(
        topic: json['topic'] as String?,
        language: json['language'] as String?,
        starsRange: (json['stars'] as String?) ?? 'stars:100..5000',
        sort: (json['sort'] as String?) ?? 'stars',
      );

  Map<String, dynamic> toJson() => {
        'topic': topic,
        'language': language,
        'stars': starsRange,
        'sort': sort,
      };
}

@immutable
class ForYouProfile {
  static const int currentSchemaVersion = 1;
  static const Duration seenTtl = Duration(days: 90);
  static const Duration coStarTtl = Duration(hours: 24);
  static const Duration geminiQueryTtl = Duration(hours: 12);
  static const int maxSeenEntries = 2000;

  const ForYouProfile({
    this.schemaVersion = currentSchemaVersion,
    this.topicArms = const {},
    this.languageArms = const {},
    this.dislikedOwners = const {},
    this.seenIds = const {},
    this.recentLikes = const [],
    this.recentDislikes = const [],
    this.coStarScores = const {},
    this.coStarCandidates = const [],
    this.coStarUpdatedAtMs = 0,
    this.geminiQueries = const [],
    this.geminiUpdatedAtMs = 0,
  });

  final int schemaVersion;
  final Map<String, BanditArm> topicArms;
  final Map<String, BanditArm> languageArms;
  final Map<String, int> dislikedOwners;
  final Map<int, int> seenIds;
  final List<RepoSignalSummary> recentLikes;
  final List<RepoSignalSummary> recentDislikes;
  final Map<int, int> coStarScores;
  final List<GitHubRepo> coStarCandidates;
  final int coStarUpdatedAtMs;
  final List<ForYouQuerySpec> geminiQueries;
  final int geminiUpdatedAtMs;

  bool isCoStarCacheFresh(DateTime now) {
    if (coStarUpdatedAtMs <= 0) return false;
    return now.millisecondsSinceEpoch - coStarUpdatedAtMs <
        coStarTtl.inMilliseconds;
  }

  bool isGeminiCacheFresh(DateTime now) {
    if (geminiUpdatedAtMs <= 0 || geminiQueries.isEmpty) return false;
    return now.millisecondsSinceEpoch - geminiUpdatedAtMs <
        geminiQueryTtl.inMilliseconds;
  }

  int get totalInteractions => recentLikes.length + recentDislikes.length;

  ForYouProfile copyWith({
    int? schemaVersion,
    Map<String, BanditArm>? topicArms,
    Map<String, BanditArm>? languageArms,
    Map<String, int>? dislikedOwners,
    Map<int, int>? seenIds,
    List<RepoSignalSummary>? recentLikes,
    List<RepoSignalSummary>? recentDislikes,
    Map<int, int>? coStarScores,
    List<GitHubRepo>? coStarCandidates,
    int? coStarUpdatedAtMs,
    List<ForYouQuerySpec>? geminiQueries,
    int? geminiUpdatedAtMs,
  }) {
    return ForYouProfile(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      topicArms: topicArms ?? this.topicArms,
      languageArms: languageArms ?? this.languageArms,
      dislikedOwners: dislikedOwners ?? this.dislikedOwners,
      seenIds: seenIds ?? this.seenIds,
      recentLikes: recentLikes ?? this.recentLikes,
      recentDislikes: recentDislikes ?? this.recentDislikes,
      coStarScores: coStarScores ?? this.coStarScores,
      coStarCandidates: coStarCandidates ?? this.coStarCandidates,
      coStarUpdatedAtMs: coStarUpdatedAtMs ?? this.coStarUpdatedAtMs,
      geminiQueries: geminiQueries ?? this.geminiQueries,
      geminiUpdatedAtMs: geminiUpdatedAtMs ?? this.geminiUpdatedAtMs,
    );
  }

  factory ForYouProfile.fromJson(Map<String, dynamic> json) {
    Map<String, BanditArm> parseArms(dynamic raw) {
      if (raw is! Map) return const {};
      final out = <String, BanditArm>{};
      for (final entry in raw.entries) {
        if (entry.value is Map<String, dynamic>) {
          out[entry.key.toString()] =
              BanditArm.fromJson(entry.value as Map<String, dynamic>);
        }
      }
      return out;
    }

    Map<int, int> parseIntMap(dynamic raw) {
      if (raw is! Map) return const {};
      final out = <int, int>{};
      for (final entry in raw.entries) {
        final k = int.tryParse(entry.key.toString());
        final v = (entry.value as num?)?.toInt();
        if (k != null && v != null) out[k] = v;
      }
      return out;
    }

    final rawDisliked = json['dislikedOwners'];
    final dislikedOwners = <String, int>{};
    if (rawDisliked is Map) {
      for (final e in rawDisliked.entries) {
        final v = (e.value as num?)?.toInt();
        if (v != null) dislikedOwners[e.key.toString()] = v;
      }
    }

    return ForYouProfile(
      schemaVersion:
          (json['schemaVersion'] as num?)?.toInt() ?? currentSchemaVersion,
      topicArms: parseArms(json['topicArms']),
      languageArms: parseArms(json['languageArms']),
      dislikedOwners: dislikedOwners,
      seenIds: parseIntMap(json['seenIds']),
      recentLikes: (json['recentLikes'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(RepoSignalSummary.fromJson)
          .toList(),
      recentDislikes: (json['recentDislikes'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(RepoSignalSummary.fromJson)
          .toList(),
      coStarScores: parseIntMap(json['coStarScores']),
      coStarCandidates: (json['coStarCandidates'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(GitHubRepo.fromJson)
          .toList(),
      coStarUpdatedAtMs: (json['coStarUpdatedAtMs'] as num?)?.toInt() ?? 0,
      geminiQueries: (json['geminiQueries'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ForYouQuerySpec.fromJson)
          .toList(),
      geminiUpdatedAtMs: (json['geminiUpdatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': schemaVersion,
        'topicArms': topicArms.map((k, v) => MapEntry(k, v.toJson())),
        'languageArms': languageArms.map((k, v) => MapEntry(k, v.toJson())),
        'dislikedOwners': dislikedOwners,
        'seenIds': seenIds.map((k, v) => MapEntry(k.toString(), v)),
        'recentLikes': recentLikes.map((e) => e.toJson()).toList(),
        'recentDislikes': recentDislikes.map((e) => e.toJson()).toList(),
        'coStarScores': coStarScores.map((k, v) => MapEntry(k.toString(), v)),
        'coStarCandidates': coStarCandidates.map((r) => r.toJson()).toList(),
        'coStarUpdatedAtMs': coStarUpdatedAtMs,
        'geminiQueries': geminiQueries.map((q) => q.toJson()).toList(),
        'geminiUpdatedAtMs': geminiUpdatedAtMs,
      };
}
