<img src="addons/godot_update/icon.svg" width="64" alt="Godot Update">

# Godot Update · 0.3.0

[**Standalone launcher / Lanceur indépendant**](https://github.com/FredsCorner-Godot/godot-update/releases/download/v0.3.0/GodotUpdate-Launcher-0.3.0.zip) · [Guide FR / EN](launcher/README.md)

Check for updates before opening any project. Select a trusted portable Standard editor once in GodotUpdate.exe, then use Godot.cmd. The launcher is optional and unsigned.

Vérifie les mises à jour avant d’ouvrir un projet. Choisis une première fois un éditeur Standard portable de confiance dans GodotUpdate.exe, puis utilise Godot.cmd. Ce lanceur facultatif est non signé.

## Editor plugin / Extension de projet

**[Download / Télécharger](https://github.com/FredsCorner-Godot/godot-update/releases/download/v0.3.0/GodotUpdate-0.3.0.zip)** · [Français](#français) · [MIT](LICENSE) · Fred’s Corner

Check for stable Godot updates inside the editor. Install a separate copy and reopen your project without replacing your existing editor.

Vérifie les versions stables depuis Godot. Installe la nouvelle version à côté de l’ancienne et rouvre ton projet.

![Godot Update demo / Démonstration](docs/demo.gif)

*Illustrative French screenshots with a fictional major release. Captures en français avec une version majeure fictive.*

## English

Unofficial community plugin for portable Windows x64 editors. Tested on Standard 4.7 → 4.8. French editor locales use French. All others use English. Restart Godot after changing the editor language. Installer diagnostics may remain in French.

### Installation and use

1. Extract **GodotUpdate-0.3.0.zip** at the project root. Keep the entire `addons/godot_update` folder, including the PowerShell installer and icon.
2. Enable **Godot Update** in **Project → Project Settings → Plugins**. The demo project already enables it. Preferences are per project.
3. Open **Updates** in the top right. Allow online mode in editor settings. Choose all stable releases, the current major version or patches only. Automatic checks run at startup at most once a day after a valid response. Manual checks remain available.
4. **Yes** downloads only. **No** skips notifications for this release. **Later** snoozes for an hour. **In 7 days** snoozes for a week.
5. Read the release notes and compatibility report. It lists enabled plugins, loaded native extensions and some C# risks. It cannot certify code, resources or SDKs. **Make an independent backup** and test on a copy, especially across major versions. Click **Install…**, acknowledge the backup and confirm.
6. Close Godot normally within two minutes. If you decline to close, click **Cancel restart** before quitting. To roll back, open your backup with the previous executable.

### How it works and limits

The plugin examines the latest 50 [godot-builds releases](https://github.com/godotengine/godot-builds/releases) for a stable Windows x64 ZIP matching Standard or .NET. HTTPS access to GitHub and its download hosts is required. No token is needed. A missing digest blocks installation. The digest and ZIP come from the same provider.

Windows PowerShell 5.1 rechecks SHA-256, extracts into a new folder under `%LOCALAPPDATA%\GodotUpdate\versions`, checks the binary with `--version` and requests a normal editor shutdown. ZIPs and logs live under `godot_update` in the editor cache. RemoteSigned applies to this process only. Windows policy may block downloaded scripts. Only enable trusted plugins.

Portable builds only. Steam, shortcuts, export templates and .NET SDKs are unchanged. .NET startup is unverified. Future archive formats and editor APIs may be incompatible.

### Tests and packaging

- Run `godot --headless --path . --script tests/catalog_test.gd` and `python tests/installer_test.py` with Python 3.10+ and Windows PowerShell. These cover version selection, invalid hashes, unsafe paths, cancellation and missing executables.
- Run `python tests/integration.py "path/to/Godot_v4.7-stable_win64_console.exe" "path/to/Godot_v4.8-stable_win64.exe.zip" --language en`. Repeat with `--language fr`. Leave both editors untouched. Only the temporary copy uses a local server, forced language, online mode and auto-confirmation. The test also exercises a bad hash and cancellation.
- `godot --headless --path . --script tests/live.gd` downloads a real public ZIP, checks size and SHA-256, then removes it without installing it.
- `python tools/package.py` builds plugin and source ZIPs plus SHA256SUMS.txt under `dist`. The Package workflow runs manually or on v-tags. Local MCP and gdUnit4 tools are excluded.

## Français

Extension communautaire indépendante pour Windows x64 portable. Godot Update suit la langue de l’éditeur au démarrage. Le français est utilisé pour les variantes françaises et l’anglais pour les autres langues. Les diagnostics PowerShell peuvent rester en français.

### Installation

1. Décompresser le ZIP à la racine du projet. Vérifier la présence de `res://addons/godot_update/plugin.cfg` et des autres fichiers du dossier, dont `install.ps1` et `icon.svg`.
2. Dans **Projet → Paramètres du projet → Extensions**, activer **Godot Update**. Le projet de démonstration l’active déjà.
3. Ouvrir **Mises à jour** pour lancer une recherche manuelle ou désactiver la vérification au démarrage. L’extension s’active par projet.

### Utilisation

Le catalogue provient des 50 dernières publications de [godot-builds](https://github.com/godotengine/godot-builds/releases). Seules les versions stables Windows x64 de la même édition (Standard ou .NET) sont proposées. La recherche automatique se fait au démarrage, au plus une fois par jour après une réponse valide. Le mode hors ligne de Godot bloque la recherche et le téléchargement. Les préférences sont locales au projet. Le menu permet de suivre toutes les versions stables, de conserver la même version majeure ou de limiter les propositions aux correctifs de la branche actuelle. **Non** ignore cette version en notification, **Plus tard** reporte d’une heure, **Dans 7 jours** d’une semaine. La recherche manuelle reste disponible.

![Dialogue de mise à jour](docs/panel.png)

**Oui** télécharge uniquement. Après contrôle SHA-256, ouvrir **Installer…**, lire les notes et confirmer la sauvegarde. Toute migration mérite une copie indépendante du projet, en particulier lors d’un changement majeur. Le bilan signale les extensions actives, les GDExtensions chargées et certains projets C# ouverts en Standard. Il ne garantit pas la compatibilité des scripts, ressources, extensions ou SDK.

![Bilan de compatibilité](docs/audit.png)

![Confirmation](docs/confirm.png)

Le programme Windows PowerShell 5.1 vérifie à nouveau l’archive, l’extrait dans un nouveau dossier sous `%LOCALAPPDATA%\GodotUpdate\versions` et teste le binaire avec `--version`. Il demande une fermeture normale de l’éditeur, attend sa sortie jusqu’à deux minutes, puis rouvre le projet. Si la fermeture est refusée, cliquer sur **Annuler la relance** dans la barre d’outils avant de quitter. Le journal et les ZIP se trouvent dans le sous-dossier `godot_update` du cache de l’éditeur. Les anciennes installations et les raccourcis ne sont pas modifiés. Pour revenir en arrière, rouvrir la sauvegarde du projet avec l’ancien exécutable.

### Limites

- Windows x64 uniquement. Pas de mise à jour des modèles d’export, de Steam, des raccourcis ou du SDK .NET. Utiliser une installation portable officielle.
- L’accès HTTPS à GitHub et à ses serveurs de téléchargement est nécessaire. Aucun jeton requis. Une empreinte absente bloque le téléchargement. L’empreinte provient de la même source que l’archive.
- Le processus PowerShell utilise RemoteSigned pour cette invocation uniquement. Une stratégie d’entreprise ou un script téléchargé non approuvé peut bloquer l’installation. Ne jamais activer une extension de provenance inconnue.
- Les futures versions majeures peuvent changer le format des archives ou les API de l’éditeur. Une version non reconnue ne sera pas installée.
- Tests locaux sous Windows avec Standard. Le téléchargement public a été testé depuis GitHub Actions. Le démarrage .NET reste à valider.

### Tests

Depuis la racine avec Godot dans le PATH, exécuter `godot --headless --path . --script res://tests/catalog_test.gd`. Pour tester une migration, utiliser uniquement une copie jetable du projet. Le ZIP de distribution contient uniquement le dossier de l’extension.


### Vérifications reproductibles

- Avec Python 3.10+ et Windows PowerShell, lancer `python tests/installer_test.py` pour contrôler les refus (empreinte, chemin dangereux, annulation et exécutable manquant).
- Pour la migration de démonstration, lancer `python tests/integration.py "chemin/vers/Godot_v4.7-stable_win64_console.exe" "chemin/vers/Godot_v4.8-stable_win64.exe.zip"`. Le test ouvre deux éditeurs successifs sur un projet temporaire, redirige uniquement sa copie du plugin vers un serveur local et utilise le véritable ZIP 4.8 Standard. Il simule aussi une empreinte erronée et un téléchargement annulé. Ne pas interagir avec les fenêtres de test.
- Le test d’intégration inclut des modifications réservées à la copie temporaire (mode réseau, serveur, confirmation automatisée). Le paquet distribué ne contient aucun pilote de test.

### Distribution

`python tools/package.py` génère les archives d’installation et de sources ainsi que `SHA256SUMS.txt` dans `dist`. Le workflow GitHub Actions peut être lancé manuellement ou lors de la création d’un tag commençant par v. Il fournit des artefacts à joindre à une release. Les outils de développement locaux gdUnit4 et Godot MCP sont exclus des archives.

Pour tester les deux langues, ajouter `--language fr` puis `--language en` à la commande d’intégration. Le test `godot --headless --path . --script tests/live.gd` télécharge une archive publique réelle, vérifie sa taille et son SHA-256, puis la supprime sans l’installer.
