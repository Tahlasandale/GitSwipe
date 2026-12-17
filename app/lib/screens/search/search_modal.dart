import 'package:flutter/material.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';

Future<String?> showSearchHubSheet(BuildContext context) async {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SearchHubSheet(),
  );
}

class _SearchHubSheet extends StatefulWidget {
  const _SearchHubSheet();

  @override
  State<_SearchHubSheet> createState() => _SearchHubSheetState();
}

class _SearchHubSheetState extends State<_SearchHubSheet> {
  final _controller = TextEditingController();

  static const _suggestions = [
    'rust cli',
    'flutter ui',
    'ai agent',
    'neovim lua',
    'astral-sh/uv',
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit([String? override]) {
    final query = (override ?? _controller.text).trim();
    if (query.isEmpty) return;
    Navigator.of(context).pop(query);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomInset + 12),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: const Color(0xF014141C),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: GitSwipeColors.glassBorder),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Search Hub',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: GitSwipeColors.cyanAccent,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Saisissez un dépôt "owner/repo" ou des mots-clés (ex. "rust terminal tool").',
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white.withValues(alpha: 0.58),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('search_hub_input'),
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                hintText: 'Requête ou owner/repo…',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _suggestions
                  .map(
                    (s) => ActionChip(
                      backgroundColor: const Color(0x14FFFFFF),
                      side: const BorderSide(color: Color(0x1FFFFFFF)),
                      label: Text(s, style: const TextStyle(fontSize: 11.5)),
                      onPressed: () => _submit(s),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('search_hub_submit'),
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: GitSwipeColors.blobCyan,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Lancer la recherche',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
