import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';
import 'package:gitswipe/widgets/common/glass_container.dart';

class VaultRepoTile extends StatelessWidget {
  const VaultRepoTile({
    super.key,
    required this.repo,
    required this.onTapAnalyzer,
    required this.onOpenExternal,
    required this.onUnstar,
    this.loadNetworkImages = true,
  });

  final GitHubRepo repo;
  final VoidCallback onTapAnalyzer;
  final VoidCallback onOpenExternal;
  final VoidCallback onUnstar;
  final bool loadNetworkImages;

  @override
  Widget build(BuildContext context) {
    final initial =
        repo.ownerLogin.isNotEmpty ? repo.ownerLogin[0].toUpperCase() : '?';
    final fallbackAvatar = CircleAvatar(
      radius: 22,
      backgroundColor: GitSwipeColors.blobIndigo.withValues(alpha: 0.45),
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTapAnalyzer,
      child: GlassContainer(
        borderRadius: 20,
        blurSigma: 18,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            if (!loadNetworkImages || repo.ownerAvatarUrl.isEmpty)
              fallbackAvatar
            else
              ClipOval(
                child: CachedNetworkImage(
                  imageUrl: repo.ownerAvatarUrl,
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  placeholder: (_, _) => fallbackAvatar,
                  errorWidget: (_, _, _) => fallbackAvatar,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    repo.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 13,
                        color: GitSwipeColors.amberUndo,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        repo.formattedStars,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.65),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (repo.language != null &&
                          repo.language!.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        Text(
                          repo.language!,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Ouvrir sur GitHub',
              onPressed: onOpenExternal,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0x14FFFFFF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 17),
            ),
            const SizedBox(width: 6),
            IconButton(
              tooltip: 'Retirer',
              onPressed: onUnstar,
              style: IconButton.styleFrom(
                backgroundColor:
                    GitSwipeColors.roseSkip.withValues(alpha: 0.16),
                foregroundColor: GitSwipeColors.roseSkip,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
            ),
          ],
        ),
      ),
    );
  }
}
