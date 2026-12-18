# ⚡ GitSwipe — Web & Android (Liquid Glass)

<p align="center">
  <img src="icon-512x512.png" width="160" alt="GitSwipe Logo" />
</p>

<p align="center">
  <strong>Découvrez du code. Swipez pour Star. Discutez avec l'IA Gemini — en application web légère (<code>index.html</code>) et en application native Android Flutter (<code>app/</code>) au design Liquid Glass sombre.</strong>
</p>

<p align="center">
  <a href="https://github.com/Tahlasandale/GitSwipe/releases/latest/download/GitSwipe.apk">
    <img src="https://img.shields.io/github/v/release/Tahlasandale/GitSwipe?label=Download%20APK%20Android&style=for-the-badge&logo=android&logoColor=11111B&color=38BDF8" alt="Download APK" />
  </a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.47.7-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Dart-3.13.5-0175C2?logo=dart&logoColor=white" alt="Dart" />
  <img src="https://img.shields.io/badge/Design-Liquid%20Glass-4F46E5" alt="Liquid Glass" />
  <img src="https://img.shields.io/badge/Tests-38%2F38%20Passing-34D399" alt="Tests" />
</p>

---

## 📱 Aperçu de l'Application Android

<table align="center">
  <tr>
    <td align="center"><strong>Découverte & Swipe Liquid Glass</strong></td>
    <td align="center"><strong>Chaos Matrix (Tags & Scan IA)</strong></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/discover.png" width="300" alt="Découverte GitSwipe" /></td>
    <td><img src="docs/screenshots/chaos_matrix.png" width="300" alt="Chaos Matrix" /></td>
  </tr>
  <tr>
    <td align="center"><strong>Coffre local / Stars GitHub</strong></td>
    <td align="center"><strong>Paramètres & Clés chiffrées</strong></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/vault.png" width="300" alt="Coffre GitSwipe" /></td>
    <td><img src="docs/screenshots/settings.png" width="300" alt="Paramètres GitSwipe" /></td>
  </tr>
</table>

---

## 💾 Fonctionnalités Principales

* **👆 Mécanique de Swipe & Undo** : glissez à droite pour étoiler (synchronisé GitHub ou Coffre local), à gauche pour passer, et annulez instantanément (avec retrait d'étoile automatique).
* **📖 README natif préchargé** : rendu Markdown complet avec réécriture automatique des images/liens relatifs, préchargement des 3 dépôts suivants et secours hors quota API via `raw.githubusercontent.com`.
* **🧠 Repo Analyzer (Gemini)** : scanne l'arborescence GitHub, priorise les 15 fichiers clés et ouvre un chat technique Markdown directement sur le code source.
* **🎲 Modes de Découverte** : *Tendances* (`J-30`), **« Pour toi »** (recommandation personnalisée 3 paliers : *Thompson Sampling* + signaux implicites + *Co-starring* GitHub + expansion Gemini + diversité *MMR*) et *Search Hub* (`owner/repo` ou détection automatique de 25+ langages).
* **🏷️ Chaos Matrix & Scan IA** : gérez vos tags de découverte et lancez un scan de votre profil (via Gemini ou extracteur sémantique 100 % hors-ligne).
* **🔒 Persistance Zéro-Perte & Sécurité** : Token GitHub et clé Gemini chiffrés dans Android Keystore (`FlutterSecureStorage`), stockage local atomique (`.tmp` + `rename` + `.prev.json`) avec *Anti-Wipe Shield*.

---

## 🏛️ Architecture du Dépôt

* **Racine (`/`)** : version web PWA autonome ([`index.html`](index.html), [`manifest.json`](manifest.json), [`sw.js`](sw.js)) conservée intacte pour l'hébergement en ligne.
* **Application Android ([`app/`](app/))** : application Flutter complète structurée en couches (`core/models`, `core/storage`, `core/domain`, `core/api`, `providers`, `theme`, `widgets`, `screens`).
* **Documentation** : [`agent.md`](agent.md) (guide d'ingénierie TDD & CI) et [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md).

---

## 🚀 Développement & Commandes (Android)

```bash
cd app

# Installer les dépendances
flutter pub get

# Porte de validation locale (obligatoire avant chaque push)
flutter analyze --no-pub
flutter test --no-pub

# Régénérer les captures Golden
flutter test --update-goldens test/screenshots/generate_screenshots_test.dart

# Compiler l'APK Release
flutter build apk --release
```
