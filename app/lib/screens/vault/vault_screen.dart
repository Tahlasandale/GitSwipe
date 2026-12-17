import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/providers/vault_provider.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';
import 'package:gitswipe/widgets/common/glass_container.dart';
import 'package:gitswipe/widgets/vault/vault_repo_tile.dart';

class VaultScreen extends ConsumerWidget {
  const VaultScreen({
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
    final vault = ref.watch(vaultProvider);

    return RefreshIndicator(
      color: GitSwipeColors.cyanAccent,
      onRefresh: () => ref.read(vaultProvider.notifier).refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                vault.isRemote ? 'Stars GitHub' : 'Coffre local',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: GitSwipeColors.cyanAccent,
                ),
              ),
              if (vault.isSyncing)
                const Text(
                  'SYNCHRO…',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.4,
                    color: GitSwipeColors.cyanAccent,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0x14FFFFFF),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${vault.items.length} dépôts',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Colors.white.withValues(alpha: 0.7),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (vault.items.isEmpty)
            GlassContainer(
              borderRadius: 24,
              padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
              child: Column(
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 40,
                    color: Colors.white.withValues(alpha: 0.3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Votre coffre est vide.\nSwipez vers la droite pour sauvegarder des pépites !',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Colors.white.withValues(alpha: 0.5),
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            )
          else
            ...vault.items.map(
              (repo) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: VaultRepoTile(
                  repo: repo,
                  loadNetworkImages: loadNetworkImages,
                  onTapAnalyzer: () => onOpenAnalyzer(repo),
                  onOpenExternal: () => onOpenUrl(repo.htmlUrl),
                  onUnstar: () async {
                    final ok =
                        await ref.read(vaultProvider.notifier).unstar(repo);
                    if (ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${repo.name} retiré.')),
                      );
                    }
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
