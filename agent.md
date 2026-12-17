# `agent.md` — Guide d'Ingénierie, TDD, Sécurité & Release Autonome (GitSwipe Android)

Ce document définit les règles strictes de conception, de développement, de test, de versioning et de publication continue de l'application Android Flutter **GitSwipe** située dans `app/`. Tout agent intervenant sur ce dépôt doit s'y conformer sans exception.

> **Règle de coexistence Web** : les fichiers à la racine (`index.html`, `manifest.json`, `sw.js`, `icon-*.png`) hébergent la version web en ligne et ne doivent **jamais** être supprimés ni cassés.

---

## 1. Priorité Absolue : Zéro-Perte de Données & Sécurité des Secrets

1. **Persistance JSON versionnée & strictement additive** :
   - Les données structurées (`vault.json`, `chaos_tags.json`, `app_settings.json`) sont persistées en JSON versionné (`schemaVersion`) et strictement additif : toute nouvelle clé doit être optionnelle à la lecture (`fromJson`) avec une valeur par défaut sûre.
   - Les secrets (**GitHub Token**, **Clé API Gemini**) sont stockés **exclusivement** dans `FlutterSecureStorage` (Android Keystore) et ne doivent **jamais** apparaître en clair dans les fichiers JSON, logs ou exports.
2. **Mises à jour APK sans désinstallation** :
   - **Ne jamais modifier** `applicationId` (`com.tahlasandale.gitswipe`) ni le keystore release dans `app/android/app/build.gradle.kts`.
   - Toujours incrémenter strictement `+build` (`versionCode`) dans `app/pubspec.yaml` à chaque release.
3. **Écritures atomiques & Bouclier Anti-Écrasement (*Anti-Wipe Shield*)** :
   - Toute écriture JSON passe par `.tmp` + `flush: true` + `rename()` atomique, avec copie précédente valide dans `.prev.json`.
   - Les écritures concurrentes passent par une file sérialisée (zéro race condition).
   - Une liste vide ne doit **jamais** écraser un fichier non vide (`vault.json`, `chaos_tags.json`) sauf action explicite (`allowEmptyOverwrite: true`).

---

## 2. Développement en TDD Strict (Red → Green → Refactor)

1. **Tests d'abord** : écrire les tests ciblés en premier pour chaque module/correctif, puis implémenter jusqu'au vert.
2. **Règle `FakeAsync` dans `testWidgets`** :
   - Ne **jamais** exécuter de vraies écritures `dart:io` asynchrones ni de vrais appels réseau dans `testWidgets`.
   - Injecter des doubles en mémoire (`InMemoryJsonStore`, `InMemorySecretStore`, clients HTTP mockés) dans `testWidgets`, et tester la persistance disque dans des `test()` purs via `Directory.systemTemp.createTempSync()`.
3. **Porte de validation locale obligatoire avant commit/push** (dans `app/`) :
   - `/home/bison/dev/flutter/bin/flutter analyze --no-pub` → **0 erreur, 0 warning**.
   - `/home/bison/dev/flutter/bin/flutter test --no-pub` → **100 % des tests au vert**.
   - `/home/bison/dev/flutter/bin/flutter test --update-goldens test/screenshots/generate_screenshots_test.dart` si l'UI a évolué (supprimer tout dossier `test/screenshots/failures/`).

---

## 3. Conventions Techniques & UI

- **Langue** : 100 % **Français** naturel dans l'interface utilisateur.
- **Design System** : **Liquid Glass sombre** fidèle à `index.html` (fond `#050505`, blobs animés floutés indigo/cyan/violet/rose, surfaces translucides `BackdropFilter`, typographie `Inter` + monospace).
- **Contrôleurs & Cycle de vie** :
  - Tout `TextEditingController`, `PageController`, `AnimationController`, `ScrollController`, `FocusNode` doit être libéré dans `dispose()`.
  - Ne **jamais** muter un provider ni appeler `notifyListeners()` de façon synchrone dans `State.dispose()`.
- **Licences** : uniquement des dépendances libres (MIT / BSD / Apache-2.0).

---

## 4. Règles Git, CI/CD & Publication Autonome

1. **Commits atomiques** (`feat(scope): ...`, `fix(scope): ...`, `test: ...`, `docs: ...`, `chore: ...`). Ne jamais commiter d'`.apk`, de `build/`, de `.jks`/`.keystore`/`key.properties` ni de `failures/`.
2. **Push & Vérification CI** :
   - Après `git push origin main`, suivre systématiquement GitHub Actions (`gh run list`, `gh run watch <run_id> --exit-status`).
   - Vérifier la publication de la GitHub Release (`GitSwipe.apk`, `GitSwipe-<tag>.apk`, `.sha256`) via `gh release view <tag>`.
3. **Auto-débogage CI** : en cas d'échec CI, lire `gh run view <run_id> --log-failed`, corriger localement, revalider `flutter analyze` + `flutter test`, commiter, re-pousser et vérifier jusqu'au vert.
