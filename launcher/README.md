# Godot Update 0.3.0 · Windows x64

## Français

Décompresse le dossier dans un emplacement permanent. Au premier démarrage, vérifie le chemin de ton éditeur, sélectionne Gestionnaire de projets puis clique sur Ouvrir Godot. Ensuite, utilise **Godot.cmd** pour le démarrage rapide. Pour créer un raccourci sur le Bureau, fais un clic droit sur Godot.cmd et choisis Envoyer vers → Bureau dans les options supplémentaires. Le lancement direct de Godot et les associations de fichiers restent inchangés.

**GodotUpdate.exe** ouvre le sélecteur. Sélectionne le gestionnaire ou choisis un fichier project.godot avec Projet…, puis sélectionne la version et ouvre-la. Le choix du gestionnaire et celui de chaque projet sont enregistrés séparément. Sauvegarde le projet avant toute migration. Aucune extension n'est nécessaire dans tes jeux.

Le lanceur propose les versions officielles Standard stables Windows x64 extraites dans Downloads sous leur nom d'origine. Vérifie le chemin avant de lancer un exécutable. Pour les autres emplacements, utilise Ajouter… et sélectionne le binaire graphique officiel, sans suffixe console. La première sélection privilégie la version détectée la plus récente. Le mode rapide ouvre le gestionnaire même si GitHub est indisponible. Annuler la vérification laisse le sélecteur ouvert.

Le contrôle au démarrage consulte les 50 dernières publications de godotengine/godot-builds. Décoche cette option pour désactiver la connexion automatique. Après confirmation, le lanceur télécharge le ZIP, contrôle la taille et utilise Windows PowerShell 5.1 pour vérifier le SHA-256, extraire et tester le binaire dans un nouveau dossier. L'empreinte vient du même fournisseur. Les réglages et chemins sont stockés sous %LOCALAPPDATA%\GodotUpdate. Les versions précédentes sont conservées. Pas de prise en charge de Steam, .NET ou des modèles d'export. Le lanceur est indépendant du réglage réseau de Godot.

## English

Extract to a permanent folder. On first launch, verify the editor path, select Project Manager and click Open Godot. Then run **Godot.cmd** for quick launch or create a desktop shortcut to it. Direct Godot launches and file associations stay unchanged. **GodotUpdate.exe** opens the selector. Choose Project Manager or browse to a project.godot file, select a trusted editor and launch. The manager and individual projects remember separate choices. Back up projects before migration. No project plugin is required.

The launcher looks for stable Windows x64 Standard builds extracted in Downloads using official names. Verify paths before launching. Use Add… for other locations and select the official non-console binary. The newest detected version is initially selected. Quick launch opens the manager even if GitHub is unreachable. Cancel the check to stay in the selector.

Startup checks query the latest 50 godotengine/godot-builds releases independently of Godot's network settings. Uncheck the startup option to go offline. With consent, the launcher downloads the ZIP, checks size and uses Windows PowerShell 5.1 to verify SHA-256, extract and test a new copy. Digest and file share the same provider. Settings, paths and installed versions live under %LOCALAPPDATA%\GodotUpdate. Older editors remain available. No Steam, .NET editor or export template updates.
