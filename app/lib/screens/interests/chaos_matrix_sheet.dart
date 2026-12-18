import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/providers/chaos_tags_provider.dart';
import 'package:gitswipe/providers/discover_provider.dart';
import 'package:gitswipe/providers/vault_provider.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

Future<void> showChaosMatrixSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ChaosMatrixSheet(),
  );
}

class ChaosMatrixSheet extends ConsumerStatefulWidget {
  const ChaosMatrixSheet({super.key});

  @override
  ConsumerState<ChaosMatrixSheet> createState() => _ChaosMatrixSheetState();
}

class _ChaosMatrixSheetState extends ConsumerState<ChaosMatrixSheet> {
  final _tagController = TextEditingController();

  @override
  void dispose() {
    _tagController.dispose();
    super.dispose();
  }

  Future<void> _addTag() async {
    final added =
        await ref.read(chaosTagsProvider.notifier).addTag(_tagController.text);
    if (added) {
      _tagController.clear();
    }
  }

  Future<void> _scanProfile() async {
    final vault = ref.read(vaultProvider).items;
    final discover = ref.read(discoverProvider).repos;
    final source = vault.isNotEmpty ? vault : discover;
    if (source.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Aucun dépôt disponible pour le scan.')),
      );
      return;
    }

    final addedCount = await ref
        .read(chaosTagsProvider.notifier)
        .scanProfile(sourceRepos: source);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          addedCount > 0
              ? '+$addedCount signaux ajoutés à la Chaos Matrix.'
              : 'Signaux déjà synchronisés.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chaos = ref.watch(chaosTagsProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 48, 12, bottomInset + 12),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xF214141C),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: GitSwipeColors.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Chaos Matrix',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: GitSwipeColors.purpleTags,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: GitSwipeColors.purpleTags.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${chaos.tags.length} tags',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: GitSwipeColors.purpleTags,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Affinez l\'algorithme : définissez vos centres d\'intérêt pour le mode « Pour toi ».',
              style: TextStyle(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('chaos_ai_scan_btn'),
                onPressed: chaos.isScanning ? null : _scanProfile,
                style: OutlinedButton.styleFrom(
                  foregroundColor: GitSwipeColors.purpleTags,
                  backgroundColor:
                      GitSwipeColors.purpleTags.withValues(alpha: 0.12),
                  side: BorderSide(
                    color: GitSwipeColors.purpleTags.withValues(alpha: 0.4),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: chaos.isScanning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: GitSwipeColors.purpleTags,
                        ),
                      )
                    : const Icon(Icons.auto_awesome_rounded, size: 17),
                label: Text(
                  chaos.isScanning
                      ? 'Analyse en cours…'
                      : 'Scan IA du profil (ou offline)',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('chaos_add_input'),
                    controller: _tagController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addTag(),
                    decoration: const InputDecoration(
                      hintText: 'Ajouter un tag (ex. docker)…',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const Key('chaos_add_btn'),
                  onPressed: _addTag,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0x26FFFFFF),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Ajouter'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0x33000000),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0x14FFFFFF)),
                ),
                child: SingleChildScrollView(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: chaos.tags
                        .map(
                          (tag) => InputChip(
                            label: Text(
                              tag,
                              style: const TextStyle(fontSize: 12),
                            ),
                            backgroundColor: const Color(0x14FFFFFF),
                            side: const BorderSide(color: Color(0x22FFFFFF)),
                            deleteIcon: const Icon(Icons.close, size: 15),
                            onDeleted: () => ref
                                .read(chaosTagsProvider.notifier)
                                .removeTag(tag),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () =>
                        ref.read(chaosTagsProvider.notifier).resetDefaults(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: GitSwipeColors.roseSkip,
                      side: BorderSide(
                        color: GitSwipeColors.roseSkip.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Réinitialiser'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Fermer',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
