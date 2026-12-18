import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gitswipe/providers/discover_provider.dart';
import 'package:gitswipe/providers/for_you_profile_provider.dart';
import 'package:gitswipe/providers/settings_provider.dart';
import 'package:gitswipe/providers/vault_provider.dart';
import 'package:gitswipe/screens/interests/chaos_matrix_sheet.dart';
import 'package:gitswipe/theme/gitswipe_theme.dart';
import 'package:gitswipe/widgets/common/confirm_dialog.dart';
import 'package:gitswipe/widgets/common/glass_container.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    required this.onOpenUrl,
  });

  final ValueChanged<String> onOpenUrl;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _ghController;
  late final TextEditingController _geminiController;
  bool _obscureGh = true;
  bool _obscureGemini = true;
  late String _selectedModel;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _ghController = TextEditingController();
    _geminiController = TextEditingController();
    _selectedModel = ref.read(settingsProvider).settings.geminiModel;
  }

  @override
  void dispose() {
    _ghController.dispose();
    _geminiController.dispose();
    super.dispose();
  }

  void _syncInitialControllers(SettingsState state) {
    if (_initialized) return;
    _ghController.text = state.githubToken;
    _geminiController.text = state.geminiApiKey;
    _selectedModel = state.settings.geminiModel;
    _initialized = true;
  }

  Future<void> _loadModels() async {
    try {
      final models = await ref
          .read(settingsProvider.notifier)
          .loadGeminiModels(_geminiController.text);
      if (!mounted) return;
      setState(() {
        if (!models.contains(_selectedModel) && models.isNotEmpty) {
          _selectedModel = models.first;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${models.length} modèles Gemini chargés.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible de charger les modèles : $e')),
      );
    }
  }

  Future<void> _save() async {
    await ref.read(settingsProvider.notifier).saveConfig(
          githubToken: _ghController.text,
          geminiApiKey: _geminiController.text,
          geminiModel: _selectedModel,
        );
    await ref.read(vaultProvider.notifier).refresh(silent: true);
    await ref.read(discoverProvider.notifier).loadFeed(reset: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Configuration enregistrée.')),
    );
  }

  Future<void> _resetForYouProfile() async {
    final confirmed = await showGlassConfirmDialog(
      context,
      title: 'Réinitialiser le profil Pour toi',
      message:
          'Efface vos préférences apprises (poids de recommandation et historique des dépôts déjà vus) sans toucher à vos clés API ni à votre Coffre.',
      confirmLabel: 'Réinitialiser',
    );
    if (!confirmed) return;

    await ref.read(forYouProfileProvider.notifier).resetProfile();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profil « Pour toi » réinitialisé.')),
    );
  }

  Future<void> _factoryReset() async {
    final confirmed = await showGlassConfirmDialog(
      context,
      title: 'Réinitialisation usine',
      message:
          'Cette action supprime vos clés API enregistrées (GitHub et Gemini) ainsi que vos préférences locales.',
      confirmLabel: 'Réinitialiser',
    );
    if (!confirmed) return;

    await ref.read(settingsProvider.notifier).factoryReset();
    if (!mounted) return;
    setState(() {
      _ghController.clear();
      _geminiController.clear();
      _selectedModel = ref.read(settingsProvider).settings.geminiModel;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Configuration réinitialisée.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(settingsProvider);
    _syncInitialControllers(state);

    final models = <String>{
      ...state.availableModels,
      _selectedModel,
    }.toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Paramètres',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => showChaosMatrixSheet(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: GitSwipeColors.purpleTags,
                side: BorderSide(
                  color: GitSwipeColors.purpleTags.withValues(alpha: 0.4),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              icon: const Icon(Icons.local_offer_outlined, size: 16),
              label: const Text('Chaos Matrix'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GlassContainer(
          borderRadius: 24,
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Token GitHub (Classic)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('settings_gh_token'),
                controller: _ghController,
                obscureText: _obscureGh,
                decoration: InputDecoration(
                  hintText: 'ghp_XXXXXXXXXXXXXXXXXXXX',
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureGh
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                    onPressed: () => setState(() => _obscureGh = !_obscureGh),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => widget.onOpenUrl('https://github.com/settings/tokens'),
                child: const Text(
                  'Requis pour synchroniser vos Stars et lever la limite API → Créer un token',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: GitSwipeColors.cyanAccent,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Clé API Gemini & Modèle',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('settings_gemini_key'),
                      controller: _geminiController,
                      obscureText: _obscureGemini,
                      decoration: InputDecoration(
                        hintText: 'AIzaSy…',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureGemini
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                          onPressed: () => setState(
                            () => _obscureGemini = !_obscureGemini,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('settings_load_models_btn'),
                    onPressed: state.isLoadingModels ? null : _loadModels,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0x26FFFFFF),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 15,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: state.isLoadingModels
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Charger'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedModel,
                dropdownColor: const Color(0xFF14141E),
                decoration: const InputDecoration(isDense: true),
                items: models
                    .map(
                      (m) => DropdownMenuItem<String>(
                        value: m,
                        child: Text(m, style: const TextStyle(fontSize: 13.5)),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedModel = val);
                },
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () =>
                    widget.onOpenUrl('https://aistudio.google.com/app/apikey'),
                child: const Text(
                  'Requis pour le Chat IA Repo Analyzer → Obtenir une clé Google AI Studio',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: GitSwipeColors.cyanAccent,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fond Liquid Glass animé'),
                value: state.settings.animateBackground,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .saveConfig(animateBackground: v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Retours haptiques'),
                value: state.settings.hapticsEnabled,
                onChanged: (v) => ref
                    .read(settingsProvider.notifier)
                    .saveConfig(hapticsEnabled: v),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('settings_save_btn'),
                  onPressed: _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Enregistrer la configuration',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  key: const Key('settings_reset_for_you_btn'),
                  onPressed: _resetForYouProfile,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white.withValues(alpha: 0.65),
                  ),
                  child: const Text('Réinitialiser le profil « Pour toi »'),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  key: const Key('settings_reset_btn'),
                  onPressed: _factoryReset,
                  style: TextButton.styleFrom(
                    foregroundColor: GitSwipeColors.roseSkip,
                  ),
                  child: const Text('Réinitialisation usine'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
