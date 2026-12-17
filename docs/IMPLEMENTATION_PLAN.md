# Plan d'Implémentation Complet — GitSwipe Android (Flutter)

> **Source de référence** : Application web existante [`index.html`](../index.html) (*GitSwipe — Liquid Glass*)
> **Méthode d'ingénierie** : Calquée sur **OctoFree** & **Kawaii Flashcards** (Cadrage → TDD strict → Zéro-perte → Golden Screenshots → CI/CD Release autonome)
> **Stack cible** : Android — **Flutter 3.47.7 / Dart 3.13.5** — `applicationId`: `com.tahlasandale.gitswipe`
> **Langue UI** : 100 % Français naturel
> **Licences** : Dépendances 100 % libres (MIT / BSD / Apache-2.0)

---

## 1. Analyse Fonctionnelle du Site Web (`index.html`) — Parité 100 %

Le site actuel ([`index.html`](../index.html)) est une application *Liquid Glass* sombre (qui a évolué depuis le README néo-brutaliste initial) articulée autour de **6 piliers** à porter intégralement en natif Flutter :

1. **Flux de Découverte par Swipe (`Discover`)**
   - **Modes** :
     - **Trending** : `created:><J-30> stars:>100`, tri `stars` desc, `per_page=30`, pagination infinie (prefetch page suivante quand il reste ≤ 8 cartes).
     - **Random Chaos** : tirage d'un tag aléatoire dans la *Chaos Matrix*, tranche de stars pondérée (`100..500` 30 %, `500..5000` 40 %, `>5000` 30 %), tri aléatoire `updated` ou `stars`, mélange aléatoire des résultats.
     - **Search Hub** :
       - Détection directe `owner/repo` (sans espace) → `GET /repos/{owner}/{repo}`.
       - Détection automatique de langage dans les mots-clés (`js`→`javascript`, `ts`→`typescript`, `py`→`python`, `rs`→`rust`, `golang`→`go`, + 25 langages) → `in:name,description,topics language:<lang> stars:>10`.
       - Fallback automatique sur requête brute si 0 résultat.
   - **Filtrage** : exclusion automatique des dépôts déjà présents dans les Stars GitHub (si token) ou dans le Coffre local (`localVault`).
   - **Mode Démo / Fallback 403** : bascule transparente sur 8 dépôts de secours (`storytold/craft-anything`, `shadcn-ui/ui`, `astral-sh/uv`, `helix-editor/helix`, `oven-sh/bun`, `charmbracelet/bubbletea`, `facebook/react`, `tailwindlabs/tailwindcss`) si rate-limit GitHub non authentifié ou erreur réseau, avec toast explicatif.
   - **Carte Dépôt** :
     - En-tête : avatar owner, `owner`, `name`, compteur d'étoiles formaté (`1.2k`).
     - Corps scrollable : description, badges langage + date de mise à jour, **README complet**.
     - Préchargement silencieux des **3 READMEs suivants** (hors mode recherche).
     - Pipeline README à 2 niveaux :
       1. `GET /repos/{owner}/{name}/readme` avec header `Accept: application/vnd.github.html` (ou Markdown brut via `raw.githubusercontent.com/{owner}/{name}/{default_branch}/README.md` en secours hors quota API).
       2. Réécriture des URLs relatives d'images (`raw.githubusercontent.com/...`) et de liens (`github.com/.../blob/...`).
     - Pied de carte : boutons **Chat IA** et **Ouvrir sur GitHub** (`url_launcher`).
   - **Interactions Swipe & Undo** :
     - Geste horizontal (seuil 90 px, rotation proportionnelle, badges flottants `SAUVER` vert / `PASSER` rouge, vibration haptique) + boutons circulaires (Passer / Annuler / Sauver).
     - **Undo** : pile `swipeHistory` complète ; annuler un swipe droit retire aussi la Star (en local ou via `DELETE /user/starred/{owner}/{name}`).

2. **Le Coffre (`Vault` / `Stars`)**
   - Sans token GitHub : coffre 100 % local persisté sur disque (`vault.json`).
   - Avec token GitHub : synchronisation directe (`GET /user/starred?per_page=100`, `PUT` / `DELETE /user/starred/{owner}/{name}`) + cache local hors-ligne.
   - Chaque carte du coffre : avatar, nom, étoiles, langage, tap pour ouvrir le **Repo Analyzer (Chat IA)**, bouton ouvrir GitHub, bouton retirer l'étoile (avec feedback).

3. **Chaos Matrix (Centres d'intérêt / Tags)**
   - 16 tags par défaut (`web`, `tool`, `game`, `ai`, `cli`, `minimal`, `automation`, `ricing`, `tui`, `chat`, `distro`, `xfce`, `window manager`, `hyprland`, `dotfiles`, `programming language`).
   - Ajout (normalisation `[a-z0-9\-_]`), suppression, réinitialisation par défaut, badge compteur en temps réel.
   - **AI Profile Scan** :
     - Si clé Gemini présente : envoi des 30 premiers dépôts (stars/vault ou flux courant) à Gemini pour extraire 8 topics techniques au format JSON.
     - **Fallback 100 % hors-ligne** : extracteur sémantique local par fréquence de tokens (filtrage stop-words, longueur 3–20, top 8).

4. **Repo Analyzer (Chat IA Gemini sur le code source)**
   - Vérification de la clé Gemini (sinon redirection vers Paramètres).
   - Chargement avec barre de progression :
     1. `GET /repos/{owner}/{name}/git/trees/{default_branch}?recursive=1`.
     2. Filtrage des blobs code/doc (`.js`, `.jsx`, `.ts`, `.tsx`, `.py`, `.dart`, `.html`, `.css`, `.json`, `.md`, `.c`, `.cpp`, `.go`, `.rs`, `.php`, `.java`, `.rb`, exclusion `node_modules`, `dist`, `.git`, `*lock*`, `vendor`, `*.min.*`).
     3. Priorisation des fichiers d'architecture (`readme`, `package.json`, `pubspec.yaml`, `cargo.toml`, `go.mod`, `pyproject.toml`, `pom.xml`, `index.*`, `main.*`, `app.*`, `core.*`), plafonné à **15 fichiers** téléchargés par lots de 5 (décodage Base64 UTF-8).
   - Chat conversationnel (contexte code tronqué à 30 000 caractères + 4 derniers tours d'historique), réponses rendues en Markdown + coloration syntaxique.

5. **Paramètres (`Config`)**
   - **GitHub Token (Classic / Fine-grained)** stocké chiffré (`FlutterSecureStorage`).
   - **Clé API Gemini** stockée chiffrée (`FlutterSecureStorage`) + bouton **Charger les modèles** (`GET /v1beta/models?key=...`, filtrage `generateContent` + `gemini`) + sélecteur de modèle (défaut `gemini-2.5-flash` ou `gemini-1.5-flash`).
   - Accès rapide à la *Chaos Matrix*, choix du thème visuel, et **Réinitialisation usine** (avec confirmation explicite).

6. **Identité Visuelle & Ergonomie Mobile**
   - **Liquid Glass sombre** fidèle à `index.html` : fond profond `#050505` avec blobs animés floutés (indigo `#4F46E5`, cyan `#0EA5E9`, violet `#8B5CF6`, rose `#EC4899`), panneaux translucides (`BackdropFilter` + bordures `white/10`), typographie `Inter` + monospace pour le code.
   - Navigation mobile fluide : `NavigationBar` / barre flottante en verre avec **swipe horizontal (`PageView`)** ou navigation par onglets (*Découvrir*, *Recherche*, *Coffre*, *Paramètres*) + accès rapide *Chaos Matrix* dans l'AppBar.

---

## 2. Règles d'Ingénierie Non Négociables (Héritées d'OctoFree & Flashcards)

1. **Zéro-Perte de Données & Sécurité des Secrets** :
   - `ghToken` et `geminiKey` stockés **exclusivement** dans `FlutterSecureStorage` (Android Keystore). Jamais dans un JSON en clair ni dans les logs.
   - Données structurées (`vault.json`, `chaos_tags.json`, `app_settings.json`, `swipe_history.json`) persistées via `AtomicJsonStore` :
     - `schemaVersion` strictement additif (clés optionnelles avec défauts sûrs).
     - Écriture `.tmp` + `flush: true` + `rename()` atomique + sauvegarde `.prev.json`.
     - File d'écriture sérialisée (zéro race condition sur ≥ 20 mutations parallèles).
     - **Anti-Wipe Shield** : une liste vide n'écrase jamais un `vault.json` ou `chaos_tags.json` non vide sans `allowEmptyOverwrite: true`.
2. **Mises à jour APK sans désinstallation** :
   - `applicationId` figé (`com.tahlasandale.gitswipe`) + keystore release fixe stocké en GitHub Secrets + incrément strict de `+build` dans `pubspec.yaml`.
3. **Règle `FakeAsync` & TDD Strict** :
   - Zéro `dart:io` réel ni appel réseau réel dans `testWidgets` (mocks en mémoire pour `GitHubApiClient`, `GeminiApiClient`, `AtomicJsonStore`, `SecretStore`).
   - Tests disque dans des `test()` purs avec `Directory.systemTemp.createTempSync()`.
   - Porte locale obligatoire avant chaque push : `flutter analyze --no-pub` (0 erreur, 0 warning) + `flutter test --no-pub` (100 % vert).
4. **Hygiène Cycle de Vie Flutter** :
   - `dispose()` systématique de tous les `TextEditingController`, `PageController`, `AnimationController`, `ScrollController`, `FocusNode`.
   - Aucune mutation de provider ni `notifyListeners()` synchrone dans `State.dispose()`.
5. **CI/CD Autonome** :
   - `release.yml` (APK signé + `GitSwipe.apk`, `GitSwipe-<tag>.apk`, `.sha256` sur GitHub Releases) + `screenshots.yml` (Golden screenshots auto-commitées `[skip ci]`).

---

## 3. Architecture Logicielle (`lib/`) & Dépendances

### 3.1 Arborescence cible

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── api/
│   │   ├── github_api_client.dart        # Dio: search, repo, readme (HTML+raw), stars, git tree & blobs
│   │   ├── gemini_api_client.dart        # Dio: listModels, generateContent (chat + AI profile scan)
│   │   └── fallback_repos.dart           # Les 8 dépôts de secours (mode démo 403 / offline)
│   ├── domain/
│   │   ├── search_query_builder.dart     # Parsing owner/repo, détection 25+ langages, requêtes Trending/Chaos
│   │   ├── readme_rewriter.dart          # Réécriture liens/images relatifs -> raw/blob GitHub
│   │   ├── local_topic_extractor.dart    # Extracteur sémantique offline (stop-words + top 8)
│   │   └── repo_file_prioritizer.dart    # Filtrage blobs + tri prioritaire (15 fichiers max)
│   ├── models/                           # Immuables, JSON strictement additif (schemaVersion)
│   │   ├── github_repo.dart
│   │   ├── swipe_action.dart
│   │   ├── chat_message.dart
│   │   └── app_settings.dart
│   └── storage/
│       ├── atomic_json_store.dart        # .tmp + rename() + .prev.json + file sérialisée + Anti-Wipe Shield
│       └── secret_store.dart             # Interface + implémentation FlutterSecureStorage
├── providers/                            # flutter_riverpod
│   ├── storage_providers.dart
│   ├── settings_provider.dart            # Token, clé Gemini, modèle, thème
│   ├── chaos_tags_provider.dart          # CRUD tags + AI/local scan
│   ├── vault_provider.dart               # Stars GitHub sync / Vault local + unstar
│   ├── discover_provider.dart            # Pile cartes, modes Trending/Chaos/Search, swipe, undo, prefetch 3 READMEs
│   └── analyzer_provider.dart            # Ingestion arbre/blobs + progression + historique chat Gemini
├── theme/
│   ├── gitswipe_theme.dart               # Palette Liquid Glass sombre + typographie Inter / JetBrains Mono
│   └── liquid_background.dart            # Blobs animés floutés (désactivable en test/reduced-motion)
├── widgets/
│   ├── common/
│   │   ├── glass_container.dart          # Surface glassmorphism réutilisable
│   │   └── confirm_dialog.dart           # Confirmation réinitialisation / actions destructives
│   ├── discover/
│   │   ├── swipe_card_stack.dart         # Geste swipe fluide, rotation, badges SAVE/SKIP, animation Undo
│   │   ├── repo_card.dart                # Header, description, badges, README Markdown/HTML, actions
│   │   └── swipe_action_bar.dart         # Boutons Passer / Undo / Sauver + haptique
│   ├── vault/
│   │   └── vault_repo_tile.dart          # Tuile dépôt + actions Ouvrir / Chat IA / Retirer
│   └── analyzer/
│       └── chat_bubble.dart              # Bulles Utilisateur / IA avec rendu Markdown + code
└── screens/
    ├── home_shell.dart                   # Navigation principale (Découvrir, Recherche, Coffre, Paramètres)
    ├── discover/discover_screen.dart     # Modes Trending / Chaos + pile de cartes
    ├── search/search_screen.dart         # Recherche hub + historique récent + résultats swipables
    ├── vault/vault_screen.dart           # Liste Stars / Vault + pull-to-refresh + état sync
    ├── interests/chaos_matrix_sheet.dart # Modal/écran gestion tags + AI Profile Scan
    ├── analyzer/analyzer_screen.dart     # Chargement progressif + chat IA sur le dépôt
    └── settings/settings_screen.dart     # Token GitHub, Clé Gemini + Load Models, Chaos Matrix, Reset
```

### 3.2 Dépendances 100 % libres (`pubspec.yaml`)

| Domaine | Package | Licence | Usage |
| :--- | :--- | :---: | :--- |
| State Management | `flutter_riverpod` | MIT | État réactif injectable et testable |
| Réseau HTTP | `dio` | MIT | Clients GitHub & Gemini, headers, timeouts, retry |
| Stockage sécurisé | `flutter_secure_storage` | BSD-3 | Token GitHub & clé API Gemini (Android Keystore) |
| Stockage local | `path_provider` | BSD-3 | Persistance JSON atomique + cache README |
| Rendu Markdown | `flutter_markdown_plus` (ou `markdown_widget`) | BSD/MIT | Rendu README & réponses Chat IA + coloration syntaxique |
| Images / Avatars | `cached_network_image` | MIT | Cache avatars GitHub & images README |
| Liens externes | `url_launcher` | BSD-3 | Ouverture dépôts et liens README dans le navigateur |
| Polices | `google_fonts` | Apache-2.0 | `Inter` + `JetBrains Mono` (avec fallback offline en test) |
| Tests / Mocks | `flutter_test`, `http_mock_adapter` | MIT | Tests unitaires Dio & tests widgets |

---

## 4. Plan d'Implémentation Ordonné en TDD (7 Phases)

### Phase 0 — Initialisation, Gouvernance & Nettoyage du Dépôt
- **Actions** :
  1. Conserver ou archiver la version web (`web_legacy/` ou branche dédiée) selon décision utilisateur, puis initialiser le projet Flutter Android (`flutter create --platforms=android --org com.tahlasandale --project-name gitswipe .`).
  2. Rédiger `agent.md` et `docs/DESIGN.md` spécifiques à GitSwipe (verrouillage des règles zéro-perte, TDD, CI).
  3. Configurer `android/app/build.gradle.kts` (`applicationId = "com.tahlasandale.gitswipe"`, signature release via `key.properties`, `minSdk = 24`, permission `INTERNET`).
  4. Configurer `.gitignore` (exclure `.apk`, `build/`, `*.jks`, `*.keystore`, `key.properties`, `test/screenshots/failures/`).
- **Vérification** : `flutter analyze --no-pub` → 0 warning.

### Phase 1 — Modèles & Stockage Atomique Zéro-Perte (TDD Pur)
- **Tests d'abord (`test/core/`)** :
  - `github_repo_test.dart` : parsing JSON GitHub complet/partiel, valeurs par défaut sûres, round-trip sérialisation.
  - `atomic_json_store_test.dart` : écriture `.tmp` → `rename`, backup `.prev.json`, récupération automatique si fichier principal corrompu, **Anti-Wipe Shield** (blocage écrasement par liste vide sauf `allowEmptyOverwrite: true`), **≥ 20 écritures concurrentes** sans perte, rétrocompatibilité `schemaVersion`.
  - `secret_store_test.dart` : contrat lecture/écriture/suppression via `InMemorySecretStore`.
- **Implémentation** : `models/*`, `atomic_json_store.dart`, `secret_store.dart`.
- **Vérification** : `flutter test test/core/` → 100 % vert.

### Phase 2 — Logique Métier Pure & Clients API GitHub / Gemini (TDD Pur)
- **Tests d'abord (`test/core/`)** :
  - `search_query_builder_test.dart` : détection `owner/repo`, mapping langages (`js`, `py`, `rs`, `golang`, etc.), génération requêtes Trending (`J-30`) & Chaos.
  - `readme_rewriter_test.dart` : réécriture images relatives (`./img.png`, `../assets/a.png`, `/logo.svg`) vers `raw.githubusercontent.com`, liens relatifs vers `github.com/.../blob/...`, préservation URLs absolues (`https://`, `data:`, `mailto:`, `#`).
  - `local_topic_extractor_test.dart` : filtrage stop-words, normalisation, top 8 topics sur une liste de dépôts.
  - `repo_file_prioritizer_test.dart` : exclusion `node_modules`/`lock`/`.min.`, priorisation `README`/`package.json`/`pubspec.yaml`/`main.*`, plafond à 15 fichiers.
  - `github_api_client_test.dart` (Dio mocké) : Trending, Search + fallback 0 résultat, Rate Limit 403 → fallback démo, Stars `GET`/`PUT`/`DELETE`, README API → fallback `raw.githubusercontent.com`, Git Tree + décodage blobs Base64 UTF-8.
  - `gemini_api_client_test.dart` (Dio mocké) : `listModels` (filtrage `generateContent` + `gemini`), extraction JSON `[...]` pour AI Profile Scan + gestion réponse malformée, `generateContent` pour le chat.
- **Implémentation** : `core/domain/*`, `core/api/*`.
- **Vérification** : `flutter test test/core/` → 100 % vert.

### Phase 3 — Providers Riverpod & Orchestration État (TDD)
- **Tests d'abord (`test/providers/`)** :
  - `settings_provider_test.dart` : chargement secrets + réglages, sauvegarde, Factory Reset.
  - `chaos_tags_provider_test.dart` : ajout normalisé sans doublon, suppression, reset défauts, AI scan avec fallback local offline.
  - `vault_provider_test.dart` : mode local (persistance `vault.json`) vs mode sync GitHub (avec token), star/unstar optimiste + rollback si échec réseau.
  - `discover_provider_test.dart` : chargement Trending/Chaos/Search, filtrage des dépôts déjà étoilés, swipe gauche/droite, **Undo** (restauration carte + unstar si swipe droit), pagination auto à `length - 8`, prefetch des 3 READMEs suivants, bascule mode démo sur 403.
  - `analyzer_provider_test.dart` : séquence Tree → Blobs par lots de 5 → progression `0..1`, envoi message chat avec fenêtre glissante des 4 derniers tours + contexte tronqué 30k chars.
- **Implémentation** : `providers/*`.
- **Vérification** : `flutter test test/providers/` → 100 % vert.

### Phase 4 — Design System Liquid Glass & Widgets Composables (TDD Widgets)
- **Tests d'abord (`test/ui/`)** *(100 % mémoire sous `FakeAsync`, zéro `dart:io`/réseau)* :
  - `swipe_card_stack_test.dart` : drag horizontal > 90 px déclenche swipe droit/gauche, < 90 px revient au centre, affichage badges `SAUVER`/`PASSER`, bouton Undo réinsère la carte.
  - `repo_card_test.dart` : affichage avatar, nom, étoiles formatées (`43.8k`), badges langage/date, rendu README Markdown, boutons Chat IA & Ouvrir.
  - `chat_bubble_test.dart` : rendu Markdown + blocs de code.
- **Implémentation** : `theme/*`, `widgets/*` (incluant retour haptique `HapticFeedback.lightImpact()` / `mediumImpact()`).
- **Vérification** : `flutter test test/ui/` → 100 % vert.

### Phase 5 — Écrans Complets & Navigation (`screens/`)
- **Tests d'abord (`test/ui/screens/`)** :
  - `home_shell_test.dart` : navigation entre onglets (*Découvrir*, *Recherche*, *Coffre*, *Paramètres*) + accès *Chaos Matrix* avec badge compteur live.
  - `discover_screen_test.dart` : bascule *Trending* ↔ *Chaos*, état chargement, état démo, boutons d'action.
  - `search_screen_test.dart` : saisie `owner/repo` et mots-clés, état 404 propre.
  - `vault_screen_test.dart` : état vide, liste dépôts, unstar, ouverture Repo Analyzer au tap.
  - `chaos_matrix_sheet_test.dart` : ajout/suppression tag, bouton AI Profile Scan, reset défauts.
  - `analyzer_screen_test.dart` : garde clé Gemini manquante → ouverture Paramètres, barre de progression, échange Q/R.
  - `settings_screen_test.dart` : masquage champs secrets, chargement modèles Gemini, sauvegarde, confirmation obligatoire sur Factory Reset.
- **Implémentation** : `screens/*`, `app.dart`, `main.dart`.
- **Vérification** : `flutter analyze --no-pub` (0 issue) + `flutter test --no-pub` (100 % vert).

### Phase 6 — Golden Screenshots, Documentation & CI/CD Autonome
- **Actions** :
  1. Créer `test/screenshots/generate_screenshots_test.dart` avec données de démo réalistes (sans réseau) générant dans `docs/screenshots/` :
     - `discover.png` (carte dépôt Liquid Glass + README)
     - `vault.png` (liste Coffre / Stars)
     - `analyzer.png` (Chat IA Gemini sur un dépôt)
     - `chaos_matrix.png` (gestion des tags + AI Scan)
     - `settings.png` (configuration tokens & modèle Gemini)
  2. Générer les captures localement (`flutter test --update-goldens test/screenshots/generate_screenshots_test.dart`) et supprimer tout `test/screenshots/failures/`.
  3. Mettre en place `.github/workflows/release.yml` (Flutter 3.47.7, Java 17, décodage keystore via GitHub Secrets, `flutter build apk --release`, publication `GitSwipe.apk`, `GitSwipe-<tag>.apk`, `.sha256`) et `.github/workflows/screenshots.yml`.
  4. Mettre à jour `README.md` (badges, lien APK direct, tableau des captures Golden, schéma Mermaid, commandes de dev).
  5. Générer le keystore release Android (en local hors Git) et pousser les 4 secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`) via `gh secret set`.
- **Vérification finale** :
  - `flutter analyze --no-pub` → 0 erreur, 0 warning.
  - `flutter test --no-pub` → 100 % vert.
  - `git push origin main` → suivi `gh run watch <run_id> --exit-status` + `gh release view v1.0.0` vérifié avec les artefacts APK et `.sha256`.

---

## 5. Points de Cadrage à Valider Avant Implémentation (`/grill-me` express)

1. **Direction visuelle** : garder le style **Liquid Glass sombre** exact de `index.html` (recommandé), ou basculer sur **Material 3 / Pixel** (comme OctoFree) ou **Néo-brutaliste** (comme l'ancien README) ?
2. **Coexistence avec le site web dans le dépôt `GitSwipe`** : remplacer la racine par le projet Flutter (en archivant `index.html` dans `web_legacy/`), ou créer le projet Flutter dans un sous-dossier `app/` ?
3. **Keystore de signature Android** : générer un nouveau keystore release dédié à GitSwipe et configurer les GitHub Secrets automatiquement via `gh secret set` ?
