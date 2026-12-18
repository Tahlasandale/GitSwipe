import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/models/swipe_action.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';
import 'package:gitswipe/providers/discover_provider.dart';
import 'package:gitswipe/providers/for_you_profile_provider.dart';
import 'package:gitswipe/providers/settings_provider.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';
import 'package:gitswipe/widgets/common/glass_container.dart';
import 'package:gitswipe/widgets/discover/repo_card.dart';
import 'package:gitswipe/widgets/discover/swipe_action_bar.dart';
import 'package:gitswipe/widgets/discover/swipe_card_stack.dart';

class DiscoverScreen extends ConsumerWidget {
  const DiscoverScreen({
    super.key,
    required this.onOpenAnalyzer,
    required this.onOpenUrl,
    this.loadNetworkImages = true,
  });

  final ValueChanged<GitHubRepo> onOpenAnalyzer;
  final ValueChanged<String> onOpenUrl;
  final bool loadNetworkImages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final discover = ref.watch(discoverProvider);
    final settings = ref.watch(settingsProvider).settings;
    final repo = discover.currentRepo;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      child: Column(
        children: [
          if (discover.isDemoMode || discover.mode == DiscoverMode.search)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x1AFFFFFF),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0x26FFFFFF)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      discover.mode == DiscoverMode.search
                          ? Icons.search_rounded
                          : Icons.bolt_rounded,
                      size: 14,
                      color: GitSwipeColors.cyanAccent,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        discover.mode == DiscoverMode.search
                            ? 'Recherche : ${discover.lastSearchQuery}'
                            : 'Mode Démo (ajoutez un token GitHub dans Paramètres)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: _buildCardArea(context, ref, discover, repo, settings.hapticsEnabled),
          ),
          const SizedBox(height: 14),
          SwipeActionBar(
            enabled: repo != null && !discover.isLoading,
            canUndo: discover.canUndo,
            hapticsEnabled: settings.hapticsEnabled,
            onSkip: () =>
                ref.read(discoverProvider.notifier).swipe(SwipeDirection.left),
            onUndo: () => ref.read(discoverProvider.notifier).undo(),
            onSave: () =>
                ref.read(discoverProvider.notifier).swipe(SwipeDirection.right),
          ),
        ],
      ),
    );
  }

  Widget _buildCardArea(
    BuildContext context,
    WidgetRef ref,
    DiscoverState discover,
    GitHubRepo? repo,
    bool hapticsEnabled,
  ) {
    if (discover.isLoading && repo == null) {
      return GlassContainer(
        borderRadius: 28,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: GitSwipeColors.cyanAccent,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Initialisation du flux…',
                style: TextStyle(
                  fontSize: 12,
                  letterSpacing: 1.2,
                  color: Colors.white.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (repo == null) {
      return GlassContainer(
        borderRadius: 28,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.code_off_rounded,
                  size: 44,
                  color: Colors.white.withValues(alpha: 0.35),
                ),
                const SizedBox(height: 12),
                Text(
                  discover.errorMessage ?? 'Plus aucun dépôt dans ce flux.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.65),
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => ref
                      .read(discoverProvider.notifier)
                      .loadFeed(mode: DiscoverMode.trending, reset: true),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text(
                    'Recharger Tendances',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SwipeCardStack(
      cardKey: ValueKey('${repo.id}_${discover.undoAnimationToken}'),
      hapticsEnabled: hapticsEnabled,
      onSwipe: (dir) => ref.read(discoverProvider.notifier).swipe(dir),
      child: RepoCard(
        repo: repo,
        readmeMarkdown: discover.readmeCache[repo.id],
        loadNetworkImages: loadNetworkImages,
        onChatTap: () => onOpenAnalyzer(repo),
        onOpenRepoTap: () {
          ref
              .read(forYouProfileProvider.notifier)
              .recordFeedback(repo, FeedbackSignal.openRepo);
          onOpenUrl(repo.htmlUrl);
        },
        onReadmeDeepScroll: () {
          ref
              .read(forYouProfileProvider.notifier)
              .recordFeedback(repo, FeedbackSignal.readmeRead);
        },
        onLinkTap: onOpenUrl,
      ),
    );
  }
}
