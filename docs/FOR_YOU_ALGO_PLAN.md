# Plan d'Implémentation Complet — Algorithme « Pour toi » (Android Flutter + Site Web)

> **Objectif** : Remplacer le mode *Random Chaos* par un mode **« Pour toi »** véritablement personnalisé, cohérent et isofonctionnel entre l'application Android ([`app/`](../app/)) et le site web ([`index.html`](../index.html)).
> **Architecture** : 100 % côté client (zéro serveur), respect strict des quotas API GitHub, persistance atomique zéro-perte (`schemaVersion` additif) et TDD strict côté Flutter.

---

## 1. Vue d'Ensemble des 3 Paliers Intégrés de Façon Cohérente

Les 3 paliers s'emboîtent dans un **pipeline unique à 4 étapes** (*Collecte → Enrichissement → Scoring → Re-ranking MMR*) avec dégradation gracieuse automatique selon les clés disponibles :

```text
[1. Génération de Candidats]
   ├── Palier 1 (Toujours actif) : Requêtes GitHub ciblées via Thompson Sampling
   │     (topic:<t> + language:<l> + pushed:><6m> + archived:false)
   ├── Palier 2 (Si Token GitHub) : Co-starring collaboratif (cache 24h)
   │     (1-2 favoris de niche < 5k★ -> 10 stargazers -> leurs stars récentes)
   └── Palier 3 (Si Clé Gemini)  : Expansion de requêtes IA (cache 12h)
         (suggestions topic+lang basées sur derniers likes + derniers rejets)
            │
            ▼
[2. Filtrage Strict]
   └── Exclusion : déjà étoilés (Vault/Stars) + déjà vus (seen_ids < 90 jours) + doublons
            │
            ▼
[3. Scoring Multi-Critères Local]
   └── Score(repo) = w1·Thompson(topics) + w2·Thompson(langage)
                   + w3·CoStarBoost + w4·Fraîcheur - w5·MalusOwnerRejeté
            │
            ▼
[4. Re-ranking de Diversité (MMR) + Wildcard]
   └── Sélection gloutonne (λ = 0.75) pénalisant la redondance sur les 4 cartes précédentes
       + injection de 15–20 % de cartes « Découverte » (wildcard)
```

---

## 2. Spécification Détaillée des Modèles & Algorithmes

### 2.1 Enrichissement du modèle `GitHubRepo` (Additif, zéro-perte)
- Ajout de champs **optionnels** dans `GitHubRepo` (compatibles avec les `vault.json` existants) :
  - `topics`: `List<String>` (ex. `['rust', 'cli', 'tui']`, issu directement du champ `topics` de l'API GitHub).
  - `pushedAt`: `DateTime?` (fraîcheur réelle des commits, plus fiable que `updated_at`).
  - `archived`: `bool` (défaut `false`, pour filtrer les projets gelés).
  - `recommendationReason`: `String?` *(non persisté ou optionnel, pour afficher l'origine : `topic`, `co-star`, `gemini`, `wildcard`)*.

### 2.2 Profil Utilisateur Local (`for_you_profile.json` / `localStorage['gs_for_you_profile']`)
Persisté via `AtomicFileJsonStore` côté Android (avec `.prev.json` + file sérialisée) et `localStorage` côté Web :
- `schemaVersion`: `1`
- `topicArms`: `Map<String, BanditArm>` (`alpha`, `beta`) — initialisé à `alpha=2.5, beta=1.0` pour les tags de la *Chaos Matrix* / *Centres d'intérêt* et les topics des favoris existants (résout le *cold start*).
- `languageArms`: `Map<String, BanditArm>` (`alpha`, `beta`) — amorcé à partir des langages du Coffre/Stars.
- `dislikedOwners`: `Map<String, int>` — compteur d'auteurs rejetés à répétition.
- `seenIds`: `Map<int, int>` (`repoId → timestampMs`) — purgé automatiquement au-delà de **90 jours** (plafonné aux 2 000 derniers IDs).
- `recentLikes` / `recentDislikes`: 15 derniers résumés compacts (`fullName`, `language`, `topics`) pour alimenter le Palier 3 (Gemini).
- `coStarCache`: `{ updatedAt, repoIdsWithCount, candidates[] }` — TTL **24h**.
- `geminiQueriesCache`: `{ updatedAt, queries[] }` — TTL **12h**.

### 2.3 Thompson Sampling (Loi Beta) avec Facteur d'Oubli ($\gamma = 0.97$)
- **Échantillonnage Beta($\alpha, \beta$)** en Dart pur & JS pur (via méthode Marsaglia & Tsang pour Gamma, ~25 lignes sans aucune dépendance externe, testable avec un `Random(seed)`).
- **Mise à jour à chaque interaction** :
  - **Star (Swipe droit)** : `reward = +1.0` sur chaque topic du dépôt + langage.
  - **Ouverture Chat IA** : `reward = +0.8` (signal fort d'intérêt technique).
  - **Ouverture lien GitHub** : `reward = +0.5`.
  - **Lecture / scroll profond du README (> 5 s ou scroll > 35 %)** : `reward = +0.3`.
  - **Swipe gauche rapide (< 2 s)** : `penalty = +1.0` sur `beta` (rejet franc) + incrément `dislikedOwners`.
  - **Swipe gauche après lecture (≥ 2 s)** : `penalty = +0.4` sur `beta` (rejet doux).
  - **Undo** : annule proprement la dernière mise à jour et retire l'ID de `seenIds`.
- **Oubli progressif** : avant chaque mise à jour d'un bras, $\alpha \leftarrow \max(1.0, 0.97 \cdot \alpha)$ et $\beta \leftarrow \max(1.0, 0.97 \cdot \beta)$ pour suivre l'évolution des goûts.

### 2.4 Palier 2 — Co-starring Collaboratif (Avec Token GitHub)
- **Condition** : `hasGitHubToken == true` et `vault.items.isNotEmpty` et cache expiré (> 24h).
- **Sélection des graines** : 2 dépôts parmi les favoris de l'utilisateur en privilégiant les **dépôts de niche** (`100 ≤ stars ≤ 5000`, sinon les 2 plus récents).
- **Exécution économe en quota** (max 12 requêtes par 24h) :
  1. `GET /repos/{owner}/{repo}/stargazers?per_page=10` (5 stargazers récents par graine).
  2. `GET /users/{login}/starred?per_page=20` pour ces 10 profils (en lots de 5).
  3. Comptage des occurrences de chaque dépôt (hors déjà étoilés / `seenIds`). Les dépôts apparaissant chez **≥ 2 stargazers** reçoivent un fort `coStarBoost`.
- **Non bloquant** : exécuté en arrière-plan ; les résultats enrichissent le pool dès qu'ils arrivent.

### 2.5 Palier 3 — Expansion de Requêtes Gemini (Optionnel, si Clé Gemini)
- **Condition** : `hasGeminiKey == true` et cache expiré (> 12h) et au moins 3 interactions enregistrées.
- **Prompt léger** : envoie les 10 derniers likes + 10 derniers rejets + tags actifs → demande un JSON de **4 combinaisons ciblées** `[{"topic": "...", "language": "...", "stars": "100..3000"}]` explorant des niches adjacentes tout en évitant les motifs rejetés.
- **Dégradation gracieuse** : si erreur ou JSON invalide, bascule silencieusement sur les requêtes Thompson Sampling du Palier 1.

### 2.6 Scoring Multi-Critères & Re-ranking MMR
- **Score brut d'un candidat** $d$ :
  $$\text{Rel}(d) = 0.45 \cdot \text{TopicScore}(d) + 0.25 \cdot \text{LangScore}(d) + 0.20 \cdot \text{CoStar}(d) + 0.10 \cdot \text{Freshness}(d) - \text{OwnerPenalty}(d)$$
  - `Freshness` : 1.0 si `pushedAt` < 30 jours, décroissance douce jusqu'à 0.2 au-delà de 12 mois.
- **Re-ranking glouton MMR ($\lambda = 0.75$)** :
  - Similarité entre deux dépôts $d_i, d_j$ = `0.5 * sameLanguage + 0.35 * jaccard(topics) + 0.15 * sameOwner`.
  - À chaque position du paquet, choisit le candidat maximisant $\lambda \cdot \text{Rel}(d_i) - (1 - \lambda) \cdot \max_{d_j \in \text{last4}} \text{Sim}(d_i, d_j)$.
  - **Injection Wildcard** : 1 carte sur 6 (~17 %) provient d'un bras peu exploré (faible $\alpha + \beta$) ou d'un tag secondaire pour casser toute bulle de filtre.

---

## 3. Plan d'Implémentation Ordonné (Android Flutter + Web)

### Phase 1 — Moteur de Recommandation Pur Dart (TDD strict)
- **Fichiers `app/lib/core/recommendation/`** :
  - `for_you_profile.dart` : modèles immuables `BanditArm`, `ForYouProfile`, `SwipeFeedbackType`, JSON additif (`schemaVersion: 1`).
  - `beta_sampler.dart` : générateur Beta($\alpha, \beta$) déterministe (seedable) en Dart pur.
  - `for_you_engine.dart` : mise à jour des bras + oubli $\gamma$, amorçage *cold start* depuis Vault + Chaos Matrix, génération de requêtes ciblées (`topic:`/`language:`/`pushed:>`/`archived:false`), scoring multi-critères, re-ranking **MMR** + wildcards.
- **Mise à jour modèle & APIs** :
  - `github_repo.dart` : ajout `topics`, `pushedAt`, `archived`, `recommendationReason`.
  - `github_api_client.dart` : ajout `fetchStargazers(repo)` et `fetchUserPublicStarred(username)` pour le Co-starring.
  - `gemini_api_client.dart` : ajout `suggestForYouQueries(likes, dislikes, tags)` pour le Palier 3.
- **Tests unitaires (`app/test/core/for_you_engine_test.dart`)** :
  - Échantillonnage Beta déterministe, convergence exploitation/exploration, facteur d'oubli.
  - Signaux positifs gradués + pénalités swipe gauche rapide vs lent + `seen_ids` (TTL 90j) + Undo.
  - Scoring multi-critères + MMR (vérifie qu'aucun bloc de 4 cartes identiques ne s'enchaîne) + ratio wildcard.
  - Co-starring (agrégation stargazers + cache 24h) + fallback si sans token / sans Gemini.

### Phase 2 — Intégration Providers & UI Android (`app/`)
- **Providers** :
  - `for_you_profile_provider.dart` : persistance atomique (`for_you_profile.json`), enregistrement des signaux (swipe + durée d'affichage + scroll README + Chat IA + Ouvrir GitHub), Co-starring async en tâche de fond, cache Gemini, réinitialisation du profil.
  - `discover_provider.dart` : renommage interne/UI `DiscoverMode.forYou` (ex `random`), branchement du pipeline 3 paliers + MMR + filtrage `seen_ids` + mesure `cardShownAt` pour distinguer rejet rapide (< 2 s) vs lecture.
- **UI Android** :
  - `home_shell.dart` : icône & libellé **« Pour toi »** (icône étincelles `Icons.auto_awesome_rounded` ou cœur/boussole) remplaçant « Aléatoire Chaos ».
  - `repo_card.dart` : badge discret optionnel indiquant la raison (*Pour toi • Rust*, *Co-star*, *Découverte*) + détection scroll README (> 35 %) pour signal positif doux.
  - `chaos_matrix_sheet.dart` & `settings_screen.dart` : libellés harmonisés (*Centres d'intérêt — Pour toi*) + bouton *Réinitialiser le profil Pour toi* (confirmé).
- **Tests widgets & Golden Screenshots** :
  - Mise à jour `app_widgets_test.dart` + `providers_test.dart` + régénération des Goldens.

### Phase 3 — Parité Complète sur le Site Web (`index.html`)
- Port exact du moteur en Vanilla JS dans [`index.html`](../index.html) :
  - Stockage `localStorage['gs_for_you_profile']` (même schéma JSON `schemaVersion: 1`).
  - Même `sampleBeta()`, mise à jour `alpha`/`beta` + oubli $\gamma$, `seen_ids` (90j), détection durée de vue + scroll README, Co-starring async si `ghToken`, expansion requêtes Gemini si `geminiKey`, scoring + MMR + wildcards.
  - Renommage du bouton/tooltip **« Pour toi »** (ex *Discover Chaos*), mise à jour de la modale *Centres d'intérêt* et bouton de réinitialisation du profil dans *Settings*.
- Vérification complète dans un navigateur / tests syntaxe JS.

### Phase 4 — Validation Locale, Bump Version & Release CI
- Bump `app/pubspec.yaml` → `1.1.0+2` (compatibilité descendante 100 % assurée, zéro perte des réglages/Vault v1.0.0).
- Porte locale obligatoire : `flutter analyze --no-pub` (0 warning) + `flutter test --no-pub` (100 % vert) + Goldens propres.
- Commits atomiques + push `origin main` → suivi `gh run watch` jusqu'à publication vérifiée de la Release `v1.1.0` (`GitSwipe.apk`).

---

## 4. Questions Rapides de Cadrage Avant Implémentation

1. **Mode au lancement** : garder *Tendances* par défaut à l'ouverture, ou démarrer directement sur **« Pour toi »** ?
2. **Badge explicatif sur la carte** : afficher un petit pill discret en mode *Pour toi* (ex. `✨ Rust • cli`, `👥 Co-star`, `🎲 Découverte`) pour comprendre pourquoi le dépôt est proposé ?
3. **Réinitialisation du profil appris** : ajouter un bouton dédié *« Réinitialiser mon profil Pour toi »* (qui remet à zéro les poids + `seen_ids` sans effacer les clés API ni le Coffre) ?
