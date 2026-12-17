class GitTreeEntry {
  const GitTreeEntry({
    required this.path,
    required this.type,
    required this.url,
  });

  final String path;
  final String type;
  final String url;

  factory GitTreeEntry.fromJson(Map<String, dynamic> json) => GitTreeEntry(
        path: (json['path'] as String?) ?? '',
        type: (json['type'] as String?) ?? '',
        url: (json['url'] as String?) ?? '',
      );
}

abstract final class RepoFilePrioritizer {
  static final RegExp _priorityPattern = RegExp(
    r'(readme|package\.json|pubspec\.yaml|cargo\.toml|go\.mod|pyproject\.toml|pom\.xml|index\.|main\.|app\.|core\.)',
    caseSensitive: false,
  );

  static final RegExp _codeExtensions = RegExp(
    r'\.(js|jsx|ts|tsx|py|dart|html|css|json|md|c|cpp|go|rs|php|java|rb|kt|swift|yaml|yml|toml)$',
    caseSensitive: false,
  );

  static final RegExp _excludedPaths = RegExp(
    r'(node_modules|dist|\.git|lock|package-lock|vendor|\.min\.)',
    caseSensitive: false,
  );

  static List<GitTreeEntry> selectKeyFiles(
    List<GitTreeEntry> tree, {
    int maxFiles = 15,
  }) {
    final codeFiles = tree.where((f) {
      return f.type == 'blob' &&
          _codeExtensions.hasMatch(f.path) &&
          !_excludedPaths.hasMatch(f.path);
    }).toList();

    codeFiles.sort((a, b) {
      final aP = _priorityPattern.hasMatch(a.path) ? 1 : 0;
      final bP = _priorityPattern.hasMatch(b.path) ? 1 : 0;
      return bP.compareTo(aP);
    });

    return codeFiles.take(maxFiles).toList();
  }
}
