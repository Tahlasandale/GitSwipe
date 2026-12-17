import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/core/domain/repo_file_prioritizer.dart';
import 'package:gitswipe/core/models/chat_message.dart';
import 'package:gitswipe/core/models/github_repo.dart';
import 'package:gitswipe/providers/app_providers.dart';
import 'package:gitswipe/providers/settings_provider.dart';

@immutable
class AnalyzerState {
  const AnalyzerState({
    this.repo,
    this.isIngesting = false,
    this.progress = 0,
    this.statusText = '',
    this.detailsText = '',
    this.repoContext = '',
    this.messages = const [],
    this.isSending = false,
  });

  final GitHubRepo? repo;
  final bool isIngesting;
  final double progress;
  final String statusText;
  final String detailsText;
  final String repoContext;
  final List<ChatMessage> messages;
  final bool isSending;

  AnalyzerState copyWith({
    GitHubRepo? repo,
    bool? isIngesting,
    double? progress,
    String? statusText,
    String? detailsText,
    String? repoContext,
    List<ChatMessage>? messages,
    bool? isSending,
  }) {
    return AnalyzerState(
      repo: repo ?? this.repo,
      isIngesting: isIngesting ?? this.isIngesting,
      progress: progress ?? this.progress,
      statusText: statusText ?? this.statusText,
      detailsText: detailsText ?? this.detailsText,
      repoContext: repoContext ?? this.repoContext,
      messages: messages ?? this.messages,
      isSending: isSending ?? this.isSending,
    );
  }
}

class AnalyzerNotifier extends StateNotifier<AnalyzerState> {
  AnalyzerNotifier(this._ref) : super(const AnalyzerState());

  final Ref _ref;

  Future<void> openRepo(GitHubRepo repo) async {
    state = AnalyzerState(
      repo: repo,
      isIngesting: true,
      progress: 0.05,
      statusText: 'Récupération de l\'arborescence…',
      detailsText: repo.fullName,
      messages: [
        ChatMessage(
          role: ChatRole.system,
          text: 'Initialisation du lien avec ${repo.name}…',
          timestamp: DateTime.now(),
        ),
      ],
    );

    try {
      final token = _ref.read(settingsProvider).githubToken;
      final api = _ref.read(githubApiProvider);
      final tree = await api.fetchRepoTree(repo, token: token);
      final files = RepoFilePrioritizer.selectKeyFiles(tree, maxFiles: 15);

      if (files.isEmpty) {
        throw Exception('Aucun fichier de code lisible trouvé.');
      }

      if (!mounted) return;
      state = state.copyWith(
        statusText: 'Téléchargement des fichiers (${files.length})…',
        progress: 0.15,
      );

      final buffer = StringBuffer();
      var downloaded = 0;

      for (var i = 0; i < files.length; i += 5) {
        final end = (i + 5 < files.length) ? i + 5 : files.length;
        final batch = files.sublist(i, end);
        final contents = await Future.wait(
          batch.map((f) async {
            try {
              final text = await api.fetchBlobContent(f.url, token: token);
              if (text.isEmpty) return '';
              return '\n-- ${f.path} --\n$text';
            } catch (_) {
              return '';
            }
          }),
        );
        for (final chunk in contents) {
          buffer.write(chunk);
        }
        downloaded = end;
        if (!mounted) return;
        state = state.copyWith(
          progress: 0.15 + (0.85 * downloaded / files.length),
          detailsText: '$downloaded/${files.length} fichiers fusionnés',
        );
      }

      if (!mounted) return;
      state = state.copyWith(
        isIngesting: false,
        progress: 1,
        repoContext: buffer.toString(),
        messages: [
          ...state.messages,
          ChatMessage(
            role: ChatRole.ai,
            text:
                'Architecture cartographiée. **${files.length} fichiers** ingérés. Posez vos questions techniques !',
            timestamp: DateTime.now(),
          ),
        ],
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isIngesting: false,
        messages: [
          ...state.messages,
          ChatMessage(
            role: ChatRole.ai,
            text: 'Erreur critique : $e',
            timestamp: DateTime.now(),
          ),
        ],
      );
    }
  }

  Future<void> sendMessage(String question) async {
    final q = question.trim();
    final settings = _ref.read(settingsProvider);
    if (q.isEmpty || !settings.hasGeminiKey || state.isSending) return;

    final userMsg = ChatMessage(
      role: ChatRole.user,
      text: q,
      timestamp: DateTime.now(),
    );
    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isSending: true,
    );

    final truncatedContext = state.repoContext.length > 30000
        ? state.repoContext.substring(0, 30000)
        : state.repoContext;

    final recentHistory = state.messages
        .where((m) => m.role != ChatRole.system)
        .toList();
    final lastFour = recentHistory.length > 4
        ? recentHistory.sublist(recentHistory.length - 4)
        : recentHistory;
    final historyStr = lastFour
        .map((m) => '${m.role == ChatRole.user ? "User" : "AI"}: ${m.text}')
        .join('\n');

    final prompt =
        'Tu es un expert en code. Analyse ce code source:\n'
        '$truncatedContext...\n(Tronqué si trop long)\n\n'
        'Historique:\n$historyStr\n'
        'Utilisateur: $q\n'
        'Réponds en français, de manière concise, technique et formatée en Markdown.';

    try {
      final reply = await _ref.read(geminiApiProvider).generateContent(
            apiKey: settings.geminiApiKey,
            model: settings.settings.geminiModel,
            prompt: prompt,
          );
      if (!mounted) return;
      state = state.copyWith(
        isSending: false,
        messages: [
          ...state.messages,
          ChatMessage(
            role: ChatRole.ai,
            text: reply,
            timestamp: DateTime.now(),
          ),
        ],
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        isSending: false,
        messages: [
          ...state.messages,
          ChatMessage(
            role: ChatRole.ai,
            text: 'Connexion interrompue : $e',
            timestamp: DateTime.now(),
          ),
        ],
      );
    }
  }

  void reset() {
    state = const AnalyzerState();
  }
}

final analyzerProvider =
    StateNotifierProvider<AnalyzerNotifier, AnalyzerState>((ref) {
  return AnalyzerNotifier(ref);
});
