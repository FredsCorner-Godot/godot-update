@tool
extends EditorPlugin

const Catalog = preload("catalog.gd")
const API := "https://api.github.com/repos/godotengine/godot-builds/releases?per_page=50"
const SECTION := "godot_update"
const TITLES := {"major":"Version majeure", "minor":"Version mineure", "patch":"Correctif"}
const WARNINGS := {
	"major":"RISQUE ÉLEVÉ • La conversion du projet peut être irréversible. Scripts, scènes et extensions peuvent cesser de fonctionner. Teste d’abord sur une copie.",
	"minor":"Des API, le rendu ou des extensions peuvent changer. Vérifie les notes de version et sauvegarde ton projet.",
	"patch":"Correctifs de la branche actuelle. Sauvegarde le projet avant de continuer."
}
enum State { IDLE, CHECK, AVAILABLE, DOWNLOAD, VERIFY, READY, INSTALL, QUIT }
var state := State.IDLE
var release := {}
var mono := OS.has_feature("mono")
var scale_factor := 1.0
var folder: String
var archive: String
var log_path: String
var helper_pid := -1
var background := false
var settings: EditorSettings
var request: HTTPRequest
var worker := Thread.new()
var toolbar: Button
var panel: Window
var toast: PanelContainer
var title_label: Label
var message: Label
var details: Label
var toast_title: Label
var action: Button
var notes: Button
var refresh: Button
var progress: ProgressBar
var confirm: ConfirmationDialog
var backup: CheckBox
var accent: Color
var scope: OptionButton
var audit: AcceptDialog
var report: TextEdit
var last_poll := 0
var last_check: Label

var french := false
const EN := {
	"Version majeure": "Major release",
	"Version mineure": "Minor release",
	"Correctif": "Patch",
	"RISQUE ÉLEVÉ • La conversion du projet peut être irréversible. Scripts, scènes et extensions peuvent cesser de fonctionner. Teste d’abord sur une copie.": "HIGH RISK • Conversion may be irreversible. Scripts, scenes and plugins may stop working. Test on a copy first.",
	"Des API, le rendu ou des extensions peuvent changer. Vérifie les notes de version et sauvegarde ton projet.": "APIs, rendering or plugins may change. Read the release notes and back up your project.",
	"Correctifs de la branche actuelle. Sauvegarde le projet avant de continuer.": "Fixes for this branch. Back up your project before continuing.",
	"Mises à jour": "Updates",
	"Recherche manuelle ou automatique sur GitHub.": "Check GitHub manually or automatically.",
	"Installation disponible uniquement sous Windows x64.": "Installation is only available on Windows x64.",
	"Godot est hors ligne. Active le mode en ligne dans les paramètres de l’éditeur, rubrique Réseau → Connexion.": "Godot is offline. Enable online mode in Editor Settings under Network → Connection.",
	"Mises à jour de Godot": "Godot updates",
	"Toutes les versions stables": "All stable releases",
	"Rester sur Godot %d.x": "Stay on Godot %d.x",
	"Correctifs %d.%d.x uniquement": "Only patches for %d.%d.x",
	"Compatibilité…": "Compatibility…",
	"Compatibilité du projet": "Project compatibility",
	"Vérifier au démarrage, une fois par jour": "Check at startup once a day",
	"Notes de version": "Release notes",
	"Revérifier": "Check again",
	"Installer et rouvrir le projet": "Install and reopen project",
	"Installer et redémarrer": "Install and restart",
	"J’ai sauvegardé mon projet et vérifié mes extensions.": "I backed up my project and checked my plugins.",
	"Télécharger cette version de Godot ?": "Download this version of Godot?",
	"Oui": "Yes",
	"Non": "No",
	"Plus tard": "Later",
	"Dans 7 jours": "In 7 days",
	"Dernière vérification réussie  ·  ": "Last successful check  ·  ",
	"jamais": "never",
	"Éditeur actuel  ·  ": "Current editor  ·  ",
	"Cible  ·  ": "Target  ·  ",
	"Aucune version sélectionnée": "No release selected",
	"\nExtensions actives à vérifier": "\nActive plugins to check",
	"• Configuration illisible  ·  ": "• Cannot read configuration  ·  ",
	"Aucune autre extension active.": "No other active plugins.",
	"\nBibliothèques natives chargées": "\nLoaded native libraries",
	"Aucune.": "None.",
	"  Versions déclarées de %s à %s": "  Declared versions from %s to %s",
	"\nÉdition  ·  ": "\nEdition  ·  ",
	"  ·  vérifier le SDK .NET": "  ·  check the .NET SDK",
	"  ·  nécessite l’édition .NET": "  ·  requires the .NET edition",
	"\nCe bilan local ne valide ni le code ni les ressources. Teste la migration sur une copie et conserve l’original.": "\nThis local report does not validate code or resources. Test migration on a copy and keep the original.",
	"%d extension(s) active(s) à tester": "%d active plugin(s) to test",
	"C# détecté avec l’éditeur Standard": "C# detected in Standard editor",
	"GDExtension à vérifier": "Check GDExtension compatibility",
	"Canal stable": "Stable channel",
	"L’éditeur actuel sera conservé. Les modèles d’export sont gérés séparément.": "Your current editor will be kept. Export templates are managed separately.",
	"Vérifier maintenant": "Check now",
	"Vérification…": "Checking…",
	"Télécharger": "Download",
	"Annuler": "Cancel",
	"Installer…": "Install…",
	"Installation…": "Installing…",
	"Annuler la relance": "Cancel restart",
	"Consultation des versions officielles…": "Checking official releases…",
	"Impossible de joindre GitHub.": "Cannot reach GitHub.",
	"Le mode hors ligne de Godot bloque le téléchargement.": "Godot offline mode blocks downloads.",
	"Cache inaccessible.": "Cache unavailable.",
	"Téléchargement de %s…": "Downloading %s…",
	"Impossible de démarrer le téléchargement.": "Cannot start download.",
	"Téléchargement annulé.": "Download canceled.",
	"\n\nL’ancienne version restera disponible. Le projet sera rouvert\ndans la nouvelle version après la fermeture de Godot.": "\n\nThe old version will remain available. Your project will reopen\nin the new version after Godot closes.",
	"Relance annulée. La version installée reste disponible.": "Restart canceled. The installed version remains available.",
	"Échec réseau (HTTP %d, résultat %d). Vérifie ta connexion ou réessaie plus tard.": "Network error (HTTP %d, result %d). Check your connection or try again later.",
	"Catalogue GitHub invalide.": "Invalid GitHub catalog.",
	"Aucune version stable plus récente trouvée pour cette édition.": "No newer stable release found for this edition.",
	"Empreinte SHA-256 absente. Installation bloquée.": "Missing SHA-256 digest. Installation blocked.",
	"Téléchargement disponible  •  ": "Download available  •  ",
	"Archive incomplète. Relance le téléchargement.": "Incomplete archive. Download again.",
	"Vérification SHA-256 de l’archive…": "Verifying archive SHA-256…",
	"Impossible de vérifier le téléchargement.": "Cannot verify download.",
	"Arrête le jeu avant de relancer l’éditeur.": "Stop the game before restarting the editor.",
	"Impossible de démarrer Windows PowerShell.": "Cannot start Windows PowerShell.",
	"Préparation et contrôle du nouvel éditeur…": "Preparing and checking the new editor…",
	"Empreinte incorrecte. Archive supprimée.": "Checksum mismatch. Archive deleted.",
	"Archive vérifiée  •  SHA-256 conforme": "Archive verified  •  SHA-256 matches",
	"PowerShell indisponible ou script bloqué par Windows.": "PowerShell unavailable or script blocked by Windows.",
	"Relance interrompue. ": "Restart interrupted. ",
	"Confirme la fermeture de Godot dans les deux minutes. Si tu restes ici, annule la relance.": "Confirm closing Godot within two minutes. If you stay here, cancel the restart.",
}


func _t(source: String) -> String:
	return source if french else EN.get(source, source)


func _enter_tree() -> void:
	if DisplayServer.get_name() == "headless":
		return
	settings = EditorInterface.get_editor_settings()
	french = str(settings.get_setting("interface/editor/editor_language")).to_lower().begins_with("fr")
	scale_factor = EditorInterface.get_editor_scale()
	folder = EditorInterface.get_editor_paths().get_cache_dir().path_join("godot_update")
	var base := EditorInterface.get_base_control()
	accent = base.get_theme_color("accent_color", "Editor")
	toolbar = _button(_t("Mises à jour"), _show_panel)
	toolbar.flat = true
	var icon_image := Image.new()
	if icon_image.load_svg_from_string(FileAccess.get_file_as_string("res://addons/godot_update/icon.svg"), scale_factor / 4.0) == OK:
		toolbar.icon = ImageTexture.create_from_image(icon_image)
	add_control_to_container(CONTAINER_TOOLBAR, toolbar)
	request = HTTPRequest.new()
	request.use_threads = true
	request.request_completed.connect(_completed)
	add_child(request)
	_build_ui(base)
	_render(_t("Recherche manuelle ou automatique sur GitHub."))
	if OS.get_name() != "Windows" or Engine.get_architecture_name() != "x86_64":
		_render(_t("Installation disponible uniquement sous Windows x64."))
		action.disabled = true
		refresh.disabled = true
	elif not _online():
		_render(_t("Godot est hors ligne. Active le mode en ligne dans les paramètres de l’éditeur, rubrique Réseau → Connexion."))
	elif _setting("auto", true) and _now() >= int(_setting("next", 0)):
		call_deferred("_check", true)

func _online() -> bool:
	return settings.get_setting("network/connection/network_mode") == 1

func _exit_tree() -> void:
	if state == State.DOWNLOAD:
		request.cancel_request()
		DirAccess.remove_absolute(archive)
	if worker.is_started():
		worker.wait_to_finish()
	if is_instance_valid(toolbar):
		remove_control_from_container(CONTAINER_TOOLBAR, toolbar)
		toolbar.queue_free()
		panel.queue_free()
		toast.queue_free()
		request.queue_free()

func _now() -> int:
	return int(Time.get_unix_time_from_system())

func _setting(key: String, fallback: Variant) -> Variant:
	return settings.get_project_metadata(SECTION, key, fallback)

func _save(key: String, value: Variant) -> void:
	settings.set_project_metadata(SECTION, key, value)

func _button(caption: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.pressed.connect(callback)
	return b

func _label(parent: Control, caption: String, size: int = 14) -> Label:
	var l := Label.new()
	l.text = caption
	l.add_theme_font_size_override("font_size", roundi(size * scale_factor))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _stack(parent: Node, pad: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	parent.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_" + side, roundi(pad * scale_factor))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", roundi(10 * scale_factor))
	margin.add_child(box)
	return box

func _build_ui(base: Control) -> void:
	panel = Window.new()
	panel.title = _t("Mises à jour de Godot")
	panel.transient = true
	panel.visible = false
	panel.close_requested.connect(panel.hide)
	base.add_child(panel)
	var box := _stack(panel, 22)
	var info := Engine.get_version_info()
	var edition := ".NET" if mono else "Standard"
	var version := "%d.%d.%d %s" % [info.major, info.minor, info.patch, info.status]
	_label(box, "GODOT   %s    /    %s    /    %s %s" % [version, edition, OS.get_name(), Engine.get_architecture_name()], 13).modulate = accent
	title_label = _label(box, "", 23)
	message = _label(box, "")
	progress = ProgressBar.new()
	box.add_child(progress)
	details = _label(box, "")
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(HSeparator.new())
	var preferences := HBoxContainer.new()
	box.add_child(preferences)
	scope = OptionButton.new()
	scope.add_item(_t("Toutes les versions stables"))
	scope.add_item(_t("Rester sur Godot %d.x") % info.major)
	scope.add_item(_t("Correctifs %d.%d.x uniquement") % [info.major, info.minor])
	scope.select(clampi(int(_setting("scope", 0)), 0, 2))
	scope.item_selected.connect(_change_scope)
	preferences.add_child(scope)
	preferences.add_spacer(false)
	preferences.add_child(_button(_t("Compatibilité…"), _show_audit))
	audit = AcceptDialog.new()
	audit.title = _t("Compatibilité du projet")
	panel.add_child(audit)
	report = TextEdit.new()
	report.editable = false
	report.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	audit.add_child(report)
	var auto_check := CheckBox.new()
	auto_check.text = _t("Vérifier au démarrage, une fois par jour")
	auto_check.button_pressed = _setting("auto", true)
	auto_check.toggled.connect(func(on: bool): _save("auto", on))
	box.add_child(auto_check)
	last_check = _label(box, "", 12)
	last_check.modulate.a = 0.8
	_update_timestamp()
	var row := HBoxContainer.new()
	box.add_child(row)
	notes = _button(_t("Notes de version"), func(): OS.shell_open(release.notes))
	row.add_child(notes)
	refresh = _button(_t("Revérifier"), _manual)
	row.add_child(refresh)
	row.add_spacer(false)
	action = _button("", _act)
	action.add_theme_color_override("font_color", accent)
	row.add_child(action)
	confirm = ConfirmationDialog.new()
	confirm.title = _t("Installer et rouvrir le projet")
	confirm.ok_button_text = _t("Installer et redémarrer")
	confirm.confirmed.connect(_install)
	panel.add_child(confirm)
	backup = CheckBox.new()
	backup.text = _t("J’ai sauvegardé mon projet et vérifié mes extensions.")
	backup.toggled.connect(func(on: bool): confirm.get_ok_button().disabled = not on)
	confirm.add_child(backup)
	toast = PanelContainer.new()
	var surface := StyleBoxFlat.new()
	surface.bg_color = base.get_theme_color("base_color", "Editor")
	surface.bg_color.a = 1.0
	surface.border_color = accent
	surface.border_width_left = roundi(4 * scale_factor)
	surface.set_corner_radius_all(roundi(7 * scale_factor))
	surface.shadow_size = roundi(8 * scale_factor)
	toast.add_theme_stylebox_override("panel", surface)
	toast.visible = false
	base.add_child(toast)
	var card := _stack(toast, 14)
	toast_title = _label(card, "", 17)
	toast_title.modulate = accent
	_label(card, _t("Télécharger cette version de Godot ?"))
	var choices := HBoxContainer.new()
	card.add_child(choices)
	choices.add_child(_button(_t("Oui"), _accept_toast))
	choices.add_child(_button(_t("Non"), _defer.bind(-1)))
	choices.add_child(_button(_t("Plus tard"), _defer.bind(3600)))
	choices.add_child(_button(_t("Dans 7 jours"), _defer.bind(604800)))
	toast.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toast.offset_left = -425 * scale_factor
	toast.offset_right = -16 * scale_factor
	toast.offset_top = 54 * scale_factor
	toast.offset_bottom = 190 * scale_factor

func _show_panel() -> void:
	toast.hide()
	if state == State.QUIT:
		_act()
	panel.popup_centered_clamped(Vector2i(Vector2(580, 445) * scale_factor))

func _change_scope(index: int) -> void:
	_save("scope", index)
	_manual()

func _update_timestamp() -> void:
	last_check.text = _t("Dernière vérification réussie  ·  ") + str(_setting("checked", _t("jamais")))
	last_check.tooltip_text = _t("Éditeur actuel  ·  ") + OS.get_executable_path()

func _show_audit() -> void:
	var lines := PackedStringArray()
	lines.append(_t("Éditeur actuel  ·  ") + Engine.get_version_info().string)
	lines.append(_t("Cible  ·  ") + release.get("version", _t("Aucune version sélectionnée")))
	if not release.is_empty():
		lines.append(_t(WARNINGS[release.kind]))
	lines.append(_t("\nExtensions actives à vérifier"))
	var count := 0
	for path in ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()):
		if path == "res://addons/godot_update/plugin.cfg":
			continue
		count += 1
		var config := ConfigFile.new()
		if config.load(path) == OK:
			lines.append("• %s  %s" % [config.get_value("plugin", "name", path), config.get_value("plugin", "version", "")])
		else:
			lines.append(_t("• Configuration illisible  ·  ") + path)
	if count == 0:
		lines.append(_t("Aucune autre extension active."))
	lines.append(_t("\nBibliothèques natives chargées"))
	var native := GDExtensionManager.get_loaded_extensions()
	if native.is_empty():
		lines.append(_t("Aucune."))
	for path in native:
		lines.append("• " + path)
		var config := ConfigFile.new()
		if config.load(path) == OK:
			lines.append(_t("  Versions déclarées de %s à %s") % [config.get_value("configuration", "compatibility_minimum", "?"), config.get_value("configuration", "compatibility_maximum", "?")])
	lines.append(_t("\nÉdition  ·  ") + (".NET" if mono else "Standard"))
	for file in DirAccess.get_files_at("res://"):
		if file.ends_with(".csproj"):
			lines.append("• " + file + (_t("  ·  vérifier le SDK .NET") if mono else _t("  ·  nécessite l’édition .NET")))
	lines.append(_t("\nCe bilan local ne valide ni le code ni les ressources. Teste la migration sur une copie et conserve l’original."))
	report.text = "\n".join(lines)
	audit.popup_centered_clamped(Vector2i(Vector2(560, 440) * scale_factor))

func _accept_toast() -> void:
	_show_panel()
	_act()

func _defer(seconds: int) -> void:
	toast.hide()
	if seconds < 0:
		_save("ignore", release.version)
	else:
		_save("next", _now() + seconds)
		get_tree().create_timer(seconds).timeout.connect(_remind.bind(release.version))

func _remind(version: String) -> void:
	if is_inside_tree() and state == State.AVAILABLE and release.version == version and not panel.visible and _setting("ignore", "") != version and _setting("auto", true):
		toast.show()

func _compatibility() -> String:
	var risks := PackedStringArray()
	var active: PackedStringArray = ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray())
	active.erase("res://addons/godot_update/plugin.cfg")
	if not active.is_empty() and release.kind != "patch":
		risks.append(_t("%d extension(s) active(s) à tester") % active.size())
	for file in DirAccess.get_files_at("res://"):
		if file.ends_with(".csproj") and not mono:
			risks.append(_t("C# détecté avec l’éditeur Standard"))
			break
	if not GDExtensionManager.get_loaded_extensions().is_empty():
		risks.append(_t("GDExtension à vérifier"))
	return " • ".join(risks)

func _render(status: String) -> void:
	scope.disabled = state not in [State.IDLE, State.AVAILABLE, State.READY]
	var found := not release.is_empty()
	title_label.text = _t("Canal stable")
	toolbar.text = _t("Mises à jour")
	details.text = _t("L’éditeur actuel sera conservé. Les modèles d’export sont gérés séparément.")
	if found:
		title_label.text = "%s  ·  %s" % [_t(TITLES[release.kind]), release.version]
		toolbar.text = "Godot " + release.version.trim_suffix("-stable")
		details.text = _t(WARNINGS[release.kind])
		var risks := _compatibility()
		if not risks.is_empty():
			details.text += "\n" + risks
	details.modulate = Color("ffac83") if release.get("kind") == "major" else Color.WHITE
	message.text = status
	notes.visible = found
	refresh.visible = found
	refresh.disabled = state not in [State.AVAILABLE, State.READY]
	progress.visible = state in [State.DOWNLOAD, State.VERIFY, State.INSTALL]
	progress.indeterminate = state != State.DOWNLOAD
	action.text = [_t("Vérifier maintenant"),_t("Vérification…"),_t("Télécharger"),_t("Annuler"),_t("Vérification…"),_t("Installer…"),_t("Installation…"),_t("Annuler la relance")][state]
	action.disabled = state in [State.CHECK, State.VERIFY, State.INSTALL] or (found and release.sha256 == "")

func _manual() -> void:
	_check(false)

func _check(silent: bool) -> void:
	if not is_inside_tree() or state not in [State.IDLE, State.AVAILABLE, State.READY]:
		return
	background = silent
	release = {}
	if not _online():
		_fail(_t("Godot est hors ligne. Active le mode en ligne dans les paramètres de l’éditeur, rubrique Réseau → Connexion."))
		return
	state = State.CHECK
	_render(_t("Consultation des versions officielles…"))
	request.download_file = ""
	request.body_size_limit = 16000000
	request.timeout = 25
	if request.request(API, ["User-Agent: Godot-Update", "Accept: application/vnd.github+json"]) != OK:
		_fail(_t("Impossible de joindre GitHub."))

func _fail(reason: String) -> void:
	state = State.IDLE if release.is_empty() else State.AVAILABLE
	_render(reason)
	if background:
		toolbar.tooltip_text = reason

func _act() -> void:
	match state:
		State.IDLE: _manual()
		State.AVAILABLE:
			if not _online():
				_fail(_t("Le mode hors ligne de Godot bloque le téléchargement."))
				return
			if release.sha256 == "":
				return
			background = false
			if DirAccess.make_dir_recursive_absolute(folder) != OK:
				_fail(_t("Cache inaccessible."))
				return
			archive = folder.path_join("%s-%s.zip" % [OS.get_process_id(), Time.get_ticks_usec()])
			request.download_file = archive
			request.body_size_limit = release.size
			request.timeout = 900
			state = State.DOWNLOAD
			progress.value = 0
			_render(_t("Téléchargement de %s…") % String.humanize_size(release.size))
			if request.request(release.url, ["User-Agent: Godot-Update"]) != OK:
				_fail(_t("Impossible de démarrer le téléchargement."))
		State.DOWNLOAD:
			request.cancel_request()
			DirAccess.remove_absolute(archive)
			_fail(_t("Téléchargement annulé."))
		State.READY:
			backup.button_pressed = false
			confirm.get_ok_button().disabled = true
			confirm.dialog_text = title_label.text + "\n\n" + details.text + _t("\n\nL’ancienne version restera disponible. Le projet sera rouvert\ndans la nouvelle version après la fermeture de Godot.")
			confirm.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			confirm.popup_centered(Vector2i(Vector2(510, 300) * scale_factor))
		State.QUIT:
			var marker := FileAccess.open(log_path + ".cancel", FileAccess.WRITE)
			if marker:
				marker.close()
				state = State.READY
				_render(_t("Relance annulée. La version installée reste disponible."))

func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if state not in [State.CHECK, State.DOWNLOAD]:
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if state == State.DOWNLOAD:
			DirAccess.remove_absolute(archive)
		_fail(_t("Échec réseau (HTTP %d, résultat %d). Vérifie ta connexion ou réessaie plus tard.") % [code, result])
		return
	if state == State.CHECK:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		if not data is Array or not data.any(func(item): return item is Dictionary and item.get("assets") is Array and item.get("tag_name") is String):
			_fail(_t("Catalogue GitHub invalide."))
			return
		release = Catalog.select_release(data, Engine.get_version_info(), mono, scope.selected)
		_save("checked", Time.get_datetime_string_from_system(false, true).left(16))
		_update_timestamp()
		_save("next", _now() + 86400)
		toolbar.tooltip_text = ""
		if release.is_empty():
			_fail(_t("Aucune version stable plus récente trouvée pour cette édition."))
			return
		state = State.AVAILABLE
		if release.sha256 == "":
			_render(_t("Empreinte SHA-256 absente. Installation bloquée."))
			return
		_render(_t("Téléchargement disponible  •  ") + String.humanize_size(release.size))
		if background and _setting("ignore", "") != release.version and not panel.visible:
			toast_title.text = title_label.text
			toast.show()
		return
	var downloaded := FileAccess.open(archive, FileAccess.READ)
	if downloaded == null or downloaded.get_length() != release.size:
		downloaded = null
		DirAccess.remove_absolute(archive)
		_fail(_t("Archive incomplète. Relance le téléchargement."))
		return
	state = State.VERIFY
	_render(_t("Vérification SHA-256 de l’archive…"))
	if worker.start(_hash_archive.bind(archive)) != OK:
		_fail(_t("Impossible de vérifier le téléchargement."))

func _hash_archive(path: String) -> String:
	return FileAccess.get_sha256(path)

func _install() -> void:
	if not backup.button_pressed or state != State.READY:
		return
	if EditorInterface.is_playing_scene():
		_render(_t("Arrête le jeu avant de relancer l’éditeur."))
		return
	log_path = archive + str(Time.get_ticks_usec()) + ".log"
	var script := ProjectSettings.globalize_path("res://addons/godot_update/install.ps1")
	var project := ProjectSettings.globalize_path("res://").path_join(".")
	var args := ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "RemoteSigned", "-File", script, "-Archive", archive,
		"-Sha256", release.sha256, "-Version", release.version, "-Edition", "mono" if mono else "standard",
		"-Project", project, "-EditorPid", str(OS.get_process_id()), "-Log", log_path]
	var shell := OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
	helper_pid = OS.create_process(shell, args)
	if helper_pid < 0:
		_render(_t("Impossible de démarrer Windows PowerShell."))
		return
	state = State.INSTALL
	_render(_t("Préparation et contrôle du nouvel éditeur…"))

func _process(_delta: float) -> void:
	if state == State.DOWNLOAD:
		progress.value = 100.0 * request.get_downloaded_bytes() / release.size
	elif state == State.VERIFY and not worker.is_alive():
		if worker.wait_to_finish() != release.sha256:
			DirAccess.remove_absolute(archive)
			_fail(_t("Empreinte incorrecte. Archive supprimée."))
		else:
			state = State.READY
			_render(_t("Archive vérifiée  •  SHA-256 conforme"))
	elif state in [State.INSTALL, State.QUIT]:
		if Time.get_ticks_msec() - last_poll < 250:
			return
		last_poll = Time.get_ticks_msec()
		if not OS.is_process_running(helper_pid):
			state = State.READY
			var reason := _t("PowerShell indisponible ou script bloqué par Windows.")
			if FileAccess.file_exists(log_path):
				var lines := FileAccess.get_file_as_string(log_path).strip_edges().split("\n")
				reason = lines[-1].trim_prefix("ERROR ")
				if not french:
					reason = "Installer error. See the diagnostic log at " + log_path
			_render(_t("Relance interrompue. ") + reason.left(155))
			message.tooltip_text = reason + "\n" + log_path
		elif state == State.INSTALL and FileAccess.file_exists(log_path):
			var log_text := FileAccess.get_file_as_string(log_path)
			if log_text.contains("READY "):
				state = State.QUIT
				_render(_t("Confirme la fermeture de Godot dans les deux minutes. Si tu restes ici, annule la relance."))
				panel.hide()
				toolbar.text = _t("Annuler la relance")




