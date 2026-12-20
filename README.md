# Godot Update · 0.1.0

**[Download / Télécharger Godot Update 0.1.0](https://raw.githubusercontent.com/fredconv/godot-update/main/downloads/GodotUpdate-0.1.0.zip)** · Windows x64 · Preview

Unofficial community plugin by Fred's Corner. Check for stable releases inside Godot, verify the ZIP and open your project in a separate editor installation. French UI. Extract the ZIP at your project root and enable **Godot Update** under Project Settings → Plugins. Back up your project first. Tested with a local 4.7 → 4.8 Standard migration. Live GitHub downloads and .NET startup still need testing.

SHA-256 `61a6655a413186d527b6581df3a941a329c2c3de6ccd1b972fb37306964dd2b5`

Extension d’éditeur en français pour Godot 4.8, Windows x64 portable. Le bouton **Mises à jour** se trouve en haut à droite. Les captures utilisent une version fictive pour illustrer une migration majeure.

![Notification dans Godot](docs/card.png)

## Installation

1. Décompresser le ZIP à la racine du projet. Vérifier la présence de `res://addons/godot_update/plugin.cfg` et de `install.ps1`.
2. Dans **Projet → Paramètres du projet → Extensions**, activer **Godot Update**. Le projet de démonstration l’active déjà.
3. Ouvrir **Mises à jour** pour lancer une recherche manuelle ou désactiver la vérification au démarrage. L’extension s’active par projet.

## Utilisation

Le catalogue provient des 50 dernières publications de [godot-builds](https://github.com/godotengine/godot-builds/releases). Seules les versions stables Windows x64 de la même édition (Standard ou .NET) sont proposées. La recherche automatique se fait au démarrage, au plus une fois par jour après une réponse valide. Le mode hors ligne de Godot bloque la recherche et le téléchargement. Les préférences sont locales au projet. Le menu permet de suivre toutes les versions stables, de conserver la même version majeure ou de limiter les propositions aux correctifs de la branche actuelle. **Non** ignore cette version en notification, **Plus tard** reporte d’une heure, **Dans 7 jours** d’une semaine. La recherche manuelle reste disponible.

![Dialogue de mise à jour](docs/panel.png)

**Oui** télécharge uniquement. Après contrôle SHA-256, ouvrir **Installer…**, lire les notes et confirmer la sauvegarde. Toute migration mérite une copie indépendante du projet, en particulier lors d’un changement majeur. Le bilan signale les extensions actives, les GDExtensions chargées et certains projets C# ouverts en Standard. Il ne garantit pas la compatibilité des scripts, ressources, extensions ou SDK.

![Bilan de compatibilité](docs/audit.png)

![Confirmation](docs/confirm.png)

Le programme Windows PowerShell 5.1 vérifie à nouveau l’archive, l’extrait dans un nouveau dossier sous `%LOCALAPPDATA%\GodotUpdate\versions` et teste le binaire avec `--version`. Il demande une fermeture normale de l’éditeur, attend sa sortie jusqu’à deux minutes, puis rouvre le projet. Si la fermeture est refusée, cliquer sur **Annuler la relance** dans la barre d’outils avant de quitter. Le journal et les ZIP se trouvent dans le sous-dossier `godot_update` du cache de l’éditeur. Les anciennes installations et les raccourcis ne sont pas modifiés. Pour revenir en arrière, rouvrir la sauvegarde du projet avec l’ancien exécutable.

## Limites de cette préversion

- Windows x64 uniquement. Pas de mise à jour des modèles d’export, de Steam, des raccourcis ou du SDK .NET. Utiliser une installation portable officielle.
- L’accès HTTPS à GitHub et à ses serveurs de téléchargement est nécessaire. Aucun jeton requis. Une empreinte absente bloque le téléchargement. L’empreinte provient de la même source que l’archive.
- Le processus PowerShell utilise RemoteSigned pour cette invocation uniquement. Une stratégie d’entreprise ou un script téléchargé non approuvé peut bloquer l’installation. Ne jamais activer une extension de provenance inconnue.
- Les futures versions majeures peuvent changer le format des archives ou les API de l’éditeur. Une version non reconnue ne sera pas installée.
- Tests locaux sous Windows avec Standard. Le téléchargement public en direct et le lancement .NET restent à valider.

## Tests

Depuis la racine avec Godot dans le PATH, exécuter `godot --headless --path . --script res://tests/catalog_test.gd`. Pour tester une migration, utiliser uniquement une copie jetable du projet. Le ZIP de distribution contient uniquement le dossier de l’extension.


### Vérifications reproductibles

- Avec Python 3.10+ et Windows PowerShell, lancer `python tests/installer_test.py` pour contrôler les refus (empreinte, chemin dangereux, annulation et exécutable manquant).
- Pour la migration de démonstration, lancer `python tests/integration.py "chemin/vers/Godot_v4.7-stable_win64_console.exe" "chemin/vers/Godot_v4.8-stable_win64.exe.zip"`. Le test ouvre deux éditeurs successifs sur un projet temporaire, redirige uniquement sa copie du plugin vers un serveur local et utilise le véritable ZIP 4.8 Standard. Il simule aussi une empreinte erronée et un téléchargement annulé. Ne pas interagir avec les fenêtres de test.
- Le test d’intégration inclut des modifications réservées à la copie temporaire (mode réseau, serveur, confirmation automatisée). Le paquet distribué ne contient aucun pilote de test.

### Distribution

`python tools/package.py` génère les archives d’installation et de sources ainsi que `SHA256SUMS.txt` dans `dist`. Le workflow GitHub Actions peut être lancé manuellement ou lors de la création d’un tag commençant par v. Il fournit des artefacts à joindre à une release. Les outils de développement locaux gdUnit4 et Godot MCP sont exclus des archives.
