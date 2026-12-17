import 'package:flutter/foundation.dart';

@immutable
class GitHubRepo {
  const GitHubRepo({
    required this.id,
    required this.name,
    required this.fullName,
    required this.ownerLogin,
    required this.ownerAvatarUrl,
    required this.htmlUrl,
    this.description,
    this.stargazersCount = 0,
    this.language,
    this.updatedAt,
    this.defaultBranch = 'main',
  });

  final int id;
  final String name;
  final String fullName;
  final String ownerLogin;
  final String ownerAvatarUrl;
  final String htmlUrl;
  final String? description;
  final int stargazersCount;
  final String? language;
  final DateTime? updatedAt;
  final String defaultBranch;

  String get formattedStars {
    if (stargazersCount > 999) {
      return '${(stargazersCount / 1000).toStringAsFixed(1)}k';
    }
    return '$stargazersCount';
  }

  factory GitHubRepo.fromJson(Map<String, dynamic> json) {
    final ownerMap = json['owner'] is Map<String, dynamic>
        ? json['owner'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final login = (ownerMap['login'] as String?) ??
        (json['ownerLogin'] as String?) ??
        'unknown';
    final avatar = (ownerMap['avatar_url'] as String?) ??
        (json['ownerAvatarUrl'] as String?) ??
        '';
    final name = (json['name'] as String?) ?? 'repo';
    final fullName = (json['full_name'] as String?) ?? '$login/$name';
    final htmlUrl =
        (json['html_url'] as String?) ?? 'https://github.com/$fullName';
    final rawUpdated = json['updated_at'] as String?;

    return GitHubRepo(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: name,
      fullName: fullName,
      ownerLogin: login,
      ownerAvatarUrl: avatar,
      htmlUrl: htmlUrl,
      description: json['description'] as String?,
      stargazersCount: (json['stargazers_count'] as num?)?.toInt() ?? 0,
      language: json['language'] as String?,
      updatedAt: rawUpdated != null ? DateTime.tryParse(rawUpdated) : null,
      defaultBranch: (json['default_branch'] as String?)?.isNotEmpty == true
          ? json['default_branch'] as String
          : 'main',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'full_name': fullName,
        'owner': {
          'login': ownerLogin,
          'avatar_url': ownerAvatarUrl,
        },
        'html_url': htmlUrl,
        'description': description,
        'stargazers_count': stargazersCount,
        'language': language,
        'updated_at': updatedAt?.toUtc().toIso8601String(),
        'default_branch': defaultBranch,
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GitHubRepo &&
        other.id == id &&
        other.name == name &&
        other.fullName == fullName &&
        other.ownerLogin == ownerLogin &&
        other.ownerAvatarUrl == ownerAvatarUrl &&
        other.htmlUrl == htmlUrl &&
        other.description == description &&
        other.stargazersCount == stargazersCount &&
        other.language == language &&
        other.updatedAt == updatedAt &&
        other.defaultBranch == defaultBranch;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        fullName,
        ownerLogin,
        ownerAvatarUrl,
        htmlUrl,
        description,
        stargazersCount,
        language,
        updatedAt,
        defaultBranch,
      );
}
