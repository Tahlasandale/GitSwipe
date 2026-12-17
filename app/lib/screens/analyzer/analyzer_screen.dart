import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/providers/analyzer_provider.dart';
import 'package:gitswipe/providers/settings_provider.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';
import 'package:gitswipe/theme/liquid_background.dart';
import 'package:gitswipe/widgets/analyzer/chat_bubble.dart';
import 'package:gitswipe/widgets/common/glass_container.dart';

class AnalyzerScreen extends ConsumerStatefulWidget {
  const AnalyzerScreen({super.key});

  @override
  ConsumerState<AnalyzerScreen> createState() => _AnalyzerScreenState();
}

class _AnalyzerScreenState extends ConsumerState<AnalyzerScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    await ref.read(analyzerProvider.notifier).sendMessage(text);
    if (_scrollController.hasClients) {
      await _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final analyzer = ref.watch(analyzerProvider);
    final animateBg = ref.watch(settingsProvider).settings.animateBackground;

    return LiquidBackground(
      animate: animateBg,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: GlassContainer(
              borderRadius: 28,
              blurSigma: 28,
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: const BoxDecoration(
                      color: Color(0x0DFFFFFF),
                      border: Border(
                        bottom: BorderSide(color: Color(0x1AFFFFFF)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                GitSwipeColors.blobPurple,
                                GitSwipeColors.blobIndigo,
                              ],
                            ),
                          ),
                          child: const Icon(
                            Icons.code_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            analyzer.repo?.fullName ?? 'Repo Analyzer',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: GitSwipeColors.roseSkip,
                            backgroundColor: const Color(0x14FFFFFF),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: const Text('Fermer'),
                        ),
                      ],
                    ),
                  ),

                  // Body
                  Expanded(
                    child: analyzer.isIngesting
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: LinearProgressIndicator(
                                      value: analyzer.progress,
                                      minHeight: 8,
                                      backgroundColor: const Color(0x1AFFFFFF),
                                      color: GitSwipeColors.cyanAccent,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    analyzer.statusText,
                                    style: const TextStyle(
                                      color: GitSwipeColors.cyanAccent,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    analyzer.detailsText,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color:
                                          Colors.white.withValues(alpha: 0.45),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(16),
                            itemCount: analyzer.messages.length,
                            itemBuilder: (_, index) =>
                                ChatBubble(message: analyzer.messages[index]),
                          ),
                  ),

                  // Input bar
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color(0x33000000),
                      border: Border(
                        top: BorderSide(color: Color(0x1AFFFFFF)),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('analyzer_chat_input'),
                            controller: _inputController,
                            enabled: !analyzer.isIngesting && !analyzer.isSending,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: InputDecoration(
                              hintText: 'Posez une question sur le code…',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide:
                                    const BorderSide(color: Color(0x26FFFFFF)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(999),
                                borderSide: const BorderSide(
                                  color: GitSwipeColors.blobCyan,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('analyzer_send_btn'),
                          onPressed:
                              (analyzer.isIngesting || analyzer.isSending)
                                  ? null
                                  : _send,
                          style: FilledButton.styleFrom(
                            backgroundColor: GitSwipeColors.blobCyan,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          child: analyzer.isSending
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Envoyer',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
