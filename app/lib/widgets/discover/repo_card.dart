import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';
import 'package:gitswipe/widgets/common/glass_container.dart';

class RepoCard extends StatefulWidget {
  const RepoCard({
    super.key,
    required this.repo,
    this.readmeMarkdown,
    required this.onChatTap,
    required this.onOpenRepoTap,
    this.onLinkTap,
    this.onReadmeDeepScroll,
    this.loadNetworkImages = true,
  });

  final GitHubRepo repo;
  final String? readmeMarkdown;
  final VoidCallback onChatTap;
  final VoidCallback onOpenRepoTap;
  final void Function(String url)? onLinkTap;
  final VoidCallback? onReadmeDeepScroll;
  final bool loadNetworkImages;

  @override
  State<RepoCard> createState() => _RepoCardState();
}

class _RepoCardState extends State<RepoCard> {
  bool _reportedDeepScroll = false;

  @override
  void didUpdateWidget(covariant RepoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repo.id != widget.repo.id) {
      _reportedDeepScroll = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    final readmeMarkdown = widget.readmeMarkdown;
    final onChatTap = widget.onChatTap;
    final onOpenRepoTap = widget.onOpenRepoTap;
    final onLinkTap = widget.onLinkTap;
    final loadNetworkImages = widget.loadNetworkImages;
    final updatedStr = repo.updatedAt != null
        ? '${repo.updatedAt!.day.toString().padLeft(2, '0')}/${repo.updatedAt!.month.toString().padLeft(2, '0')}/${repo.updatedAt!.year}'
        : null;

    return GlassContainer(
      borderRadius: 28,
      blurSigma: 26,
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: const BoxDecoration(
              color: Color(0x0DFFFFFF),
              border: Border(
                bottom: BorderSide(color: Color(0x1AFFFFFF)),
              ),
            ),
            child: Row(
              children: [
                _OwnerAvatar(
                  login: repo.ownerLogin,
                  avatarUrl: repo.ownerAvatarUrl,
                  loadNetwork: loadNetworkImages,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        repo.ownerLogin,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        repo.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0x1AFFFFFF),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0x1FFFFFFF)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 14,
                        color: GitSwipeColors.amberUndo,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        repo.formattedStars,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Scrollable content (Description + Badges + README)
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (!_reportedDeepScroll &&
                    widget.onReadmeDeepScroll != null &&
                    notification.metrics.maxScrollExtent > 120 &&
                    notification.metrics.pixels /
                            notification.metrics.maxScrollExtent >
                        0.35) {
                  _reportedDeepScroll = true;
                  widget.onReadmeDeepScroll!();
                }
                return false;
              },
              child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0x0DFFFFFF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0x1AFFFFFF)),
                    ),
                    child: Text(
                      repo.description?.trim().isNotEmpty == true
                          ? repo.description!
                          : 'Aucune description fournie.',
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.5,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (repo.language != null && repo.language!.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: GitSwipeColors.blueAccent
                                .withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: GitSwipeColors.blueAccent
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            repo.language!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF93C5FD),
                            ),
                          ),
                        ),
                      if (updatedStr != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0x0DFFFFFF),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0x1AFFFFFF)),
                          ),
                          child: Text(
                            'MàJ : $updatedStr',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Divider(color: Color(0x1AFFFFFF), height: 1),
                  const SizedBox(height: 16),
                  if (readmeMarkdown == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Column(
                          children: [
                            const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: GitSwipeColors.cyanAccent,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Chargement du README…',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    MarkdownBody(
                      data: readmeMarkdown,
                      selectable: false,
                      styleSheet: GitSwipeTheme.markdownStyle(context),
                      onTapLink: (text, href, title) {
                        if (href != null && onLinkTap != null) {
                          onLinkTap(href);
                        }
                      },
                      // ignore: deprecated_member_use
                      imageBuilder: (uri, title, alt) {
                        if (!loadNetworkImages) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CachedNetworkImage(
                              imageUrl: uri.toString(),
                              fit: BoxFit.contain,
                              errorWidget: (_, _, _) => const SizedBox.shrink(),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Footer Actions
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0x33000000),
              border: Border(
                top: BorderSide(color: Color(0x1AFFFFFF)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onChatTap,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: const Color(0x1AFFFFFF),
                      side: const BorderSide(color: Color(0x26FFFFFF)),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                    label: const Text(
                      'Chat IA',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onOpenRepoTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: const Text(
                      'Ouvrir',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OwnerAvatar extends StatelessWidget {
  const _OwnerAvatar({
    required this.login,
    required this.avatarUrl,
    required this.loadNetwork,
  });

  final String login;
  final String avatarUrl;
  final bool loadNetwork;

  @override
  Widget build(BuildContext context) {
    final initial = login.isNotEmpty ? login[0].toUpperCase() : '?';
    final fallback = CircleAvatar(
      radius: 21,
      backgroundColor: GitSwipeColors.blobIndigo.withValues(alpha: 0.45),
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 16,
        ),
      ),
    );

    if (!loadNetwork || avatarUrl.isEmpty) return fallback;

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: avatarUrl,
        width: 42,
        height: 42,
        fit: BoxFit.cover,
        placeholder: (_, _) => fallback,
        errorWidget: (_, _, _) => fallback,
      ),
    );
  }
}
