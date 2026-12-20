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

func _enter_tree() -> void:
	if DisplayServer.get_name() == "headless":
		return
	settings = EditorInterface.get_editor_settings()
	scale_factor = EditorInterface.get_editor_scale()
	folder = EditorInterface.get_editor_paths().get_cache_dir().path_join("godot_update")
	var base := EditorInterface.get_base_control()
	accent = base.get_theme_color("accent_color", "Editor")
	toolbar = _button("Mises à jour", _show_panel)
	toolbar.flat = true
	toolbar.icon = base.get_theme_icon("Reload", "EditorIcons")
	add_control_to_container(CONTAINER_TOOLBAR, toolbar)
	request = HTTPRequest.new()
	request.use_threads = true
	request.request_completed.connect(_completed)
	add_child(request)
	_build_ui(base)
	_render("Recherche manuelle ou automatique sur GitHub.")
	if OS.get_name() != "Windows" or Engine.get_architecture_name() != "x86_64":
		_render("Installation disponible uniquement sous Windows x64.")
		action.disabled = true
		refresh.disabled = true
	elif not _online():
		_render("Godot est hors ligne. Active le mode en ligne dans les paramètres de l’éditeur, rubrique Réseau → Connexion.")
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
	panel.title = "Mises à jour de Godot"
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
	scope.add_item("Toutes les versions stables")
	scope.add_item("Rester sur Godot %d.x" % info.major)
	scope.add_item("Correctifs %d.%d.x uniquement" % [info.major, info.minor])
	scope.select(clampi(int(_setting("scope", 0)), 0, 2))
	scope.item_selected.connect(_change_scope)
	preferences.add_child(scope)
	preferences.add_spacer(false)
	preferences.add_child(_button("Compatibilité…", _show_audit))
	audit = AcceptDialog.new()
	audit.title = "Compatibilité du projet"
	panel.add_child(audit)
	report = TextEdit.new()
	report.editable = false
	report.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	audit.add_child(report)
	var auto_check := CheckBox.new()
	auto_check.text = "Vérifier au démarrage, une fois par jour"
	auto_check.button_pressed = _setting("auto", true)
	auto_check.toggled.connect(func(on: bool): _save("auto", on))
	box.add_child(auto_check)
	last_check = _label(box, "", 12)
	last_check.modulate.a = 0.8
	_update_timestamp()
	var row := HBoxContainer.new()
	box.add_child(row)
	notes = _button("Notes de version", func(): OS.shell_open(release.notes))
	row.add_child(notes)
	refresh = _button("Revérifier", _manual)
	row.add_child(refresh)
	row.add_spacer(false)
	action = _button("", _act)
	action.add_theme_color_override("font_color", accent)
	row.add_child(action)
	confirm = ConfirmationDialog.new()
	confirm.title = "Installer et rouvrir le projet"
	confirm.ok_button_text = "Installer et redémarrer"
	confirm.confirmed.connect(_install)
	panel.add_child(confirm)
	backup = CheckBox.new()
	backup.text = "J’ai sauvegardé mon projet et vérifié mes extensions."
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
	_label(card, "Télécharger cette version de Godot ?")
	var choices := HBoxContainer.new()
	card.add_child(choices)
	choices.add_child(_button("Oui", _accept_toast))
	choices.add_child(_button("Non", _defer.bind(-1)))
	choices.add_child(_button("Plus tard", _defer.bind(3600)))
	choices.add_child(_button("Dans 7 jours", _defer.bind(604800)))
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
	last_check.text = "Dernière vérification réussie  ·  " + str(_setting("checked", "jamais"))
	last_check.tooltip_text = "Éditeur actuel  ·  " + OS.get_executable_path()

func _show_audit() -> void:
	var lines := PackedStringArray()
	lines.append("Éditeur actuel  ·  " + Engine.get_version_info().string)
	lines.append("Cible  ·  " + release.get("version", "Aucune version sélectionnée"))
	if not release.is_empty():
		lines.append(WARNINGS[release.kind])
	lines.append("\nExtensions actives à vérifier")
	var count := 0
	for path in ProjectSettings.get_setting("editor_plugins/enabled", PackedStringArray()):
		if path == "res://addons/godot_update/plugin.cfg":
			continue
		count += 1
		var config := ConfigFile.new()
		if config.load(path) == OK:
			lines.append("• %s  %s" % [config.get_value("plugin", "name", path), config.get_value("plugin", "version", "")])
		else:
			lines.append("• Configuration illisible  ·  " + path)
	if count == 0:
		lines.append("Aucune autre extension active.")
	lines.append("\nBibliothèques natives chargées")
	var native := GDExtensionManager.get_loaded_extensions()
	if native.is_empty():
		lines.append("Aucune.")
	for path in native:
		lines.append("• " + path)
		var config := ConfigFile.new()
		if config.load(path) == OK:
			lines.append("  Versions déclarées de %s à %s" % [config.get_value("configuration", "compatibility_minimum", "?"), config.get_value("configuration", "compatibility_maximum", "?")])
	lines.append("\nÉdition  ·  " + (".NET" if mono else "Standard"))
	for file in DirAccess.get_files_at("res://"):
		if file.ends_with(".csproj"):
			lines.append("• " + file + ("  ·  vérifier le SDK .NET" if mono else "  ·  nécessite l’édition .NET"))
	lines.append("\nCe bilan local ne valide ni le code ni les ressources. Teste la migration sur une copie et conserve l’original.")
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
		risks.append("%d extension(s) active(s) à tester" % active.size())
	for file in DirAccess.get_files_at("res://"):
		if file.ends_with(".csproj") and not mono:
			risks.append("C# détecté avec l’éditeur Standard")
			break
	if not GDExtensionManager.get_loaded_extensions().is_empty():
		risks.append("GDExtension à vérifier")
	return " • ".join(risks)

func _render(status: String) -> void:
	scope.disabled = state not in [State.IDLE, State.AVAILABLE, State.READY]
	var found := not release.is_empty()
	title_label.text = "Canal stable"
	toolbar.text = "Mises à jour"
	details.text = "L’éditeur actuel sera conservé. Les modèles d’export sont gérés séparément."
	if found:
		title_label.text = "%s  ·  %s" % [TITLES[release.kind], release.version]
		toolbar.text = "Godot " + release.version.trim_suffix("-stable")
		details.text = WARNINGS[release.kind]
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
	action.text = ["Vérifier maintenant","Vérification…","Télécharger","Annuler","Vérification…","Installer…","Installation…","Annuler la relance"][state]
	action.disabled = state in [State.CHECK, State.VERIFY, State.INSTALL] or (found and release.sha256 == "")

func _manual() -> void:
	_check(false)

func _check(silent: bool) -> void:
	if not is_inside_tree() or state not in [State.IDLE, State.AVAILABLE, State.READY]:
		return
	background = silent
	release = {}
	if not _online():
		_fail("Godot est hors ligne. Active le mode en ligne dans les paramètres de l’éditeur, rubrique Réseau → Connexion.")
		return
	state = State.CHECK
	_render("Consultation des versions officielles…")
	request.download_file = ""
	request.body_size_limit = 16000000
	request.timeout = 25
	if request.request(API, ["User-Agent: Godot-Update", "Accept: application/vnd.github+json"]) != OK:
		_fail("Impossible de joindre GitHub.")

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
				_fail("Le mode hors ligne de Godot bloque le téléchargement.")
				return
			if release.sha256 == "":
				return
			background = false
			if DirAccess.make_dir_recursive_absolute(folder) != OK:
				_fail("Cache inaccessible.")
				return
			archive = folder.path_join("%s-%s.zip" % [OS.get_process_id(), Time.get_ticks_usec()])
			request.download_file = archive
			request.body_size_limit = release.size
			request.timeout = 900
			state = State.DOWNLOAD
			progress.value = 0
			_render("Téléchargement de %s…" % String.humanize_size(release.size))
			if request.request(release.url, ["User-Agent: Godot-Update"]) != OK:
				_fail("Impossible de démarrer le téléchargement.")
		State.DOWNLOAD:
			request.cancel_request()
			DirAccess.remove_absolute(archive)
			_fail("Téléchargement annulé.")
		State.READY:
			backup.button_pressed = false
			confirm.get_ok_button().disabled = true
			confirm.dialog_text = title_label.text + "\n\n" + details.text + "\n\nL’ancienne version restera disponible. Le projet sera rouvert\ndans la nouvelle version après la fermeture de Godot."
			confirm.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			confirm.popup_centered(Vector2i(Vector2(510, 300) * scale_factor))
		State.QUIT:
			var marker := FileAccess.open(log_path + ".cancel", FileAccess.WRITE)
			if marker:
				marker.close()
				state = State.READY
				_render("Relance annulée. La version installée reste disponible.")

func _completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if state not in [State.CHECK, State.DOWNLOAD]:
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if state == State.DOWNLOAD:
			DirAccess.remove_absolute(archive)
		_fail("Échec réseau (HTTP %d, résultat %d). Vérifie ta connexion ou réessaie plus tard." % [code, result])
		return
	if state == State.CHECK:
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		if not data is Array or not data.any(func(item): return item is Dictionary and item.get("assets") is Array and item.get("tag_name") is String):
			_fail("Catalogue GitHub invalide.")
			return
		release = Catalog.select_release(data, Engine.get_version_info(), mono, scope.selected)
		_save("checked", Time.get_datetime_string_from_system(false, true).left(16))
		_update_timestamp()
		_save("next", _now() + 86400)
		toolbar.tooltip_text = ""
		if release.is_empty():
			_fail("Aucune version stable plus récente trouvée pour cette édition.")
			return
		state = State.AVAILABLE
		if release.sha256 == "":
			_render("Empreinte SHA-256 absente. Installation bloquée.")
			return
		_render("Téléchargement disponible  •  " + String.humanize_size(release.size))
		if background and _setting("ignore", "") != release.version and not panel.visible:
			toast_title.text = title_label.text
			toast.show()
		return
	var downloaded := FileAccess.open(archive, FileAccess.READ)
	if downloaded == null or downloaded.get_length() != release.size:
		downloaded = null
		DirAccess.remove_absolute(archive)
		_fail("Archive incomplète. Relance le téléchargement.")
		return
	state = State.VERIFY
	_render("Vérification SHA-256 de l’archive…")
	if worker.start(_hash_archive.bind(archive)) != OK:
		_fail("Impossible de vérifier le téléchargement.")

func _hash_archive(path: String) -> String:
	return FileAccess.get_sha256(path)

func _install() -> void:
	if not backup.button_pressed or state != State.READY:
		return
	if EditorInterface.is_playing_scene():
		_render("Arrête le jeu avant de relancer l’éditeur.")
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
		_render("Impossible de démarrer Windows PowerShell.")
		return
	state = State.INSTALL
	_render("Préparation et contrôle du nouvel éditeur…")

func _process(_delta: float) -> void:
	if state == State.DOWNLOAD:
		progress.value = 100.0 * request.get_downloaded_bytes() / release.size
	elif state == State.VERIFY and not worker.is_alive():
		if worker.wait_to_finish() != release.sha256:
			DirAccess.remove_absolute(archive)
			_fail("Empreinte incorrecte. Archive supprimée.")
		else:
			state = State.READY
			_render("Archive vérifiée  •  SHA-256 conforme")
	elif state in [State.INSTALL, State.QUIT]:
		if Time.get_ticks_msec() - last_poll < 250:
			return
		last_poll = Time.get_ticks_msec()
		if not OS.is_process_running(helper_pid):
			state = State.READY
			var reason := "PowerShell indisponible ou script bloqué par Windows."
			if FileAccess.file_exists(log_path):
				var lines := FileAccess.get_file_as_string(log_path).strip_edges().split("\n")
				reason = lines[-1].trim_prefix("ERROR ")
			_render("Relance interrompue. " + reason.left(155))
			message.tooltip_text = reason + "\n" + log_path
		elif state == State.INSTALL and FileAccess.file_exists(log_path):
			var log_text := FileAccess.get_file_as_string(log_path)
			if log_text.contains("READY "):
				state = State.QUIT
				_render("Confirme la fermeture de Godot dans les deux minutes. Si tu restes ici, annule la relance.")
				panel.hide()
				toolbar.text = "Annuler la relance"




