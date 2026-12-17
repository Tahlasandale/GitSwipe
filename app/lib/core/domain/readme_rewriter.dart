import 'package:gitswipe/core/models/github_repo.dart';

abstract final class ReadmeRewriter {
  static final RegExp _absolutePrefix =
      RegExp(r'^(https?:|data:|mailto:|#|//)', caseSensitive: false);
  static final RegExp _leadingDots = RegExp(r'^(\.\./|\./|/)+');

  static final RegExp _mdImageRegex = RegExp(r'!\[([^\]]*)\]\(([^)\s]+)(\s+"[^"]*")?\)');
  static final RegExp _mdLinkRegex = RegExp(r'(?<!!)\[([^\]]+)\]\(([^)\s]+)(\s+"[^"]*")?\)');
  static final RegExp _htmlImgRegex =
      RegExp(r'''(<img[^>]*\ssrc=["'])([^"']+)(["'])''', caseSensitive: false);

  static String rewriteMarkdown(String markdown, GitHubRepo repo) {
    if (markdown.isEmpty || repo.ownerLogin.isEmpty || repo.name.isEmpty) {
      return markdown;
    }

    final branch = repo.defaultBranch.isNotEmpty ? repo.defaultBranch : 'main';
    final rawBase =
        'https://raw.githubusercontent.com/${repo.ownerLogin}/${repo.name}/$branch/';
    final blobBase =
        'https://github.com/${repo.ownerLogin}/${repo.name}/blob/$branch/';

    var result = markdown.replaceAllMapped(_mdImageRegex, (match) {
      final alt = match.group(1) ?? '';
      final url = match.group(2) ?? '';
      final title = match.group(3) ?? '';
      if (_absolutePrefix.hasMatch(url)) return match.group(0)!;
      final clean = url.replaceFirst(_leadingDots, '');
      return '![$alt]($rawBase$clean$title)';
    });

    result = result.replaceAllMapped(_mdLinkRegex, (match) {
      final label = match.group(1) ?? '';
      final url = match.group(2) ?? '';
      final title = match.group(3) ?? '';
      if (_absolutePrefix.hasMatch(url)) return match.group(0)!;
      final clean = url.replaceFirst(_leadingDots, '');
      return '[$label]($blobBase$clean$title)';
    });

    result = result.replaceAllMapped(_htmlImgRegex, (match) {
      final prefix = match.group(1)!;
      final url = match.group(2)!;
      final suffix = match.group(3)!;
      if (_absolutePrefix.hasMatch(url)) return match.group(0)!;
      final clean = url.replaceFirst(_leadingDots, '');
      return '$prefix$rawBase$clean$suffix';
    });

    return result;
  }
}
