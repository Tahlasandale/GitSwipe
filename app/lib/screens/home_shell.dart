import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/core/recommendation/for_you_profile.dart';
import 'package:gitswipe/providers/analyzer_provider.dart';
import 'package:gitswipe/providers/chaos_tags_provider.dart';
import 'package:gitswipe/providers/discover_provider.dart';
import 'package:gitswipe/providers/for_you_profile_provider.dart';
import 'package:gitswipe/providers/settings_provider.dart';
import 'package:gitswipe/providers/vault_provider.dart';
import 'package:gitswipe/screens/analyzer/analyzer_screen.dart';
import 'package:gitswipe/screens/discover/discover_screen.dart';
import 'package:gitswipe/screens/interests/chaos_matrix_sheet.dart';
import 'package:gitswipe/screens/search/search_modal.dart';
import 'package:gitswipe/screens/settings/settings_screen.dart';
import 'package:gitswipe/screens/vault/vault_screen.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';
import 'package:gitswipe/theme/liquid_background.dart';
import 'package:gitswipe/widgets/common/glass_container.dart';
import 'package:url_launcher/url_launcher.dart';

enum _HomeTab { discover, vault, settings }

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({
    super.key,
    this.autoBoot = true,
    this.loadNetworkImages = true,
  });

  final bool autoBoot;
  final bool loadNetworkImages;

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  _HomeTab _activeTab = _HomeTab.discover;

  @override
  void initState() {
    super.initState();
    if (widget.autoBoot) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
    }
  }

  Future<void> _boot() async {
    await ref.read(settingsProvider.notifier).load();
    await ref.read(chaosTagsProvider.notifier).load();
    await ref.read(forYouProfileProvider.notifier).load();
    await ref.read(vaultProvider.notifier).load();
    await ref
        .read(discoverProvider.notifier)
        .loadFeed(mode: DiscoverMode.trending, reset: true);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openAnalyzer(GitHubRepo repo) async {
    final settings = ref.read(settingsProvider);
    if (!settings.hasGeminiKey) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Clé API Gemini requise pour le Repo Analyzer.'),
        ),
      );
      setState(() => _activeTab = _HomeTab.settings);
      return;
    }

    ref
        .read(forYouProfileProvider.notifier)
        .recordFeedback(repo, FeedbackSignal.aiChat);
    ref.read(analyzerProvider.notifier).openRepo(repo);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AnalyzerScreen()),
    );
  }

  Future<void> _openSearch() async {
    final query = await showSearchHubSheet(context);
    if (query == null || query.isEmpty) return;
    setState(() => _activeTab = _HomeTab.discover);
    await ref.read(discoverProvider.notifier).executeSearch(query);
  }

  @override
  Widget build(BuildContext context) {
    final discoverMode = ref.watch(discoverProvider).mode;
    final tagCount = ref.watch(chaosTagsProvider).tags.length;
    final animateBg = ref.watch(settingsProvider).settings.animateBackground;

    return LiquidBackground(
      animate: animateBg,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              // Floating Liquid Glass Header
              GlassContainer(
                borderRadius: 22,
                blurSigma: 24,
                margin: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: [
                            GitSwipeColors.cyanAccent,
                            GitSwipeColors.blueAccent,
                          ],
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                        ),
                      ),
                      child: const Icon(
                        Icons.code_rounded,
                        size: 17,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'GitSwipe',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    _NavIconButton(
                      key: const Key('nav_trending'),
                      tooltip: 'Tendances',
                      icon: Icons.bolt_rounded,
                      active: _activeTab == _HomeTab.discover &&
                          discoverMode == DiscoverMode.trending,
                      onTap: () {
                        final alreadyDiscoverTrending =
                            _activeTab == _HomeTab.discover &&
                                discoverMode == DiscoverMode.trending;
                        final switchingBackFromOtherTab =
                            _activeTab != _HomeTab.discover &&
                                discoverMode == DiscoverMode.trending &&
                                ref.read(discoverProvider).repos.isNotEmpty;
                        setState(() => _activeTab = _HomeTab.discover);
                        if (!switchingBackFromOtherTab ||
                            alreadyDiscoverTrending) {
                          ref.read(discoverProvider.notifier).loadFeed(
                                mode: DiscoverMode.trending,
                                reset: true,
                              );
                        }
                      },
                    ),
                    _NavIconButton(
                      key: const Key('nav_for_you'),
                      tooltip: 'Pour toi',
                      icon: Icons.auto_awesome_rounded,
                      active: _activeTab == _HomeTab.discover &&
                          discoverMode == DiscoverMode.forYou,
                      onTap: () {
                        setState(() => _activeTab = _HomeTab.discover);
                        ref
                            .read(discoverProvider.notifier)
                            .loadFeed(mode: DiscoverMode.forYou, reset: true);
                      },
                    ),
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _NavIconButton(
                          key: const Key('nav_interests'),
                          tooltip: 'Chaos Matrix',
                          icon: Icons.local_offer_outlined,
                          active: false,
                          tint: GitSwipeColors.purpleTags,
                          onTap: () => showChaosMatrixSheet(context),
                        ),
                        Positioned(
                          right: 1,
                          top: 1,
                          child: IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: GitSwipeColors.blobPurple,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$tagCount',
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    _NavIconButton(
                      key: const Key('nav_search'),
                      tooltip: 'Recherche',
                      icon: Icons.search_rounded,
                      active: _activeTab == _HomeTab.discover &&
                          discoverMode == DiscoverMode.search,
                      onTap: _openSearch,
                    ),
                    _NavIconButton(
                      key: const Key('nav_vault'),
                      tooltip: 'Coffre',
                      icon: Icons.inventory_2_outlined,
                      active: _activeTab == _HomeTab.vault,
                      onTap: () {
                        setState(() => _activeTab = _HomeTab.vault);
                        ref.read(vaultProvider.notifier).refresh();
                      },
                    ),
                    _NavIconButton(
                      key: const Key('nav_settings'),
                      tooltip: 'Paramètres',
                      icon: Icons.tune_rounded,
                      active: _activeTab == _HomeTab.settings,
                      onTap: () =>
                          setState(() => _activeTab = _HomeTab.settings),
                    ),
                  ],
                ),
              ),

              // Active View
              Expanded(
                child: switch (_activeTab) {
                  _HomeTab.discover => DiscoverScreen(
                      onOpenAnalyzer: _openAnalyzer,
                      onOpenUrl: _openUrl,
                      loadNetworkImages: widget.loadNetworkImages,
                    ),
                  _HomeTab.vault => VaultScreen(
                      onOpenAnalyzer: _openAnalyzer,
                      onOpenUrl: _openUrl,
                      loadNetworkImages: widget.loadNetworkImages,
                    ),
                  _HomeTab.settings => SettingsScreen(onOpenUrl: _openUrl),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.active,
    required this.onTap,
    this.tint,
  });

  final String tooltip;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          margin: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            color: active ? const Color(0x33FFFFFF) : const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  active ? const Color(0x4DFFFFFF) : const Color(0x1AFFFFFF),
            ),
          ),
          child: Icon(
            icon,
            size: 18,
            color: tint ??
                (active ? Colors.white : Colors.white.withValues(alpha: 0.7)),
          ),
        ),
      ),
    );
  }
}
