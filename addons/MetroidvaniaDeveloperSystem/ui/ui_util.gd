@tool
class_name MDSUi
extends RefCounted
## Small widget helpers shared by the MetSys and non-linear panels.

static var _type_icons: Dictionary = {}

static func label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l

static func hint(text: String) -> Label:
	var l := label(text)
	l.modulate.a = 0.6
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String, tooltip: String) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	return b

static func menu_button(text: String, tooltip := "") -> MenuButton:
	var m := MenuButton.new()
	m.text = text
	m.flat = false
	m.tooltip_text = tooltip
	return m

# --- Fitting on the screen -----------------------------------------------------------------------

## [param rect] made to fit inside [param usable]: no bigger than it, then moved inside it. An
## empty [param usable] (no screen, as when headless) leaves it as it is.
static func fit_rect(rect: Rect2i, usable: Rect2i) -> Rect2i:
	if not usable.has_area():
		return rect
	var s := rect.size.min(usable.size)
	return Rect2i(rect.position.clamp(usable.position, usable.end - s), s)

## The usable area (without taskbars and docks of the desktop) of the screen [param window] is
## on, in screen px. Empty when there is no screen.
static func usable_screen_rect(window: Window) -> Rect2i:
	var screen := window.current_screen if window else DisplayServer.SCREEN_OF_MAIN_WINDOW
	return DisplayServer.screen_get_usable_rect(screen)

## The usable area of the screen holding most of [param rect] (screen px), else of the main
## window's screen.
static func usable_screen_rect_at(rect: Rect2i) -> Rect2i:
	var best := Rect2i()
	var best_area := 0
	for i in DisplayServer.get_screen_count():
		var u := DisplayServer.screen_get_usable_rect(i)
		var a := u.intersection(rect).get_area()
		if a > best_area:
			best_area = a
			best = u
	return best if best_area > 0 else DisplayServer.screen_get_usable_rect(DisplayServer.SCREEN_OF_MAIN_WINDOW)

## How big a dialog over [param window] may be: 92% of that window when dialogs are drawn
## inside it, else of its screen.
static func popup_limit(window: Window) -> Vector2i:
	var lim := Vector2i(1 << 20, 1 << 20)
	if not window:
		return lim
	if window.gui_embed_subwindows or window.is_embedded():
		lim = Vector2i(Vector2(window.size) * 0.92)
	var usable := usable_screen_rect(window)
	if usable.has_area():
		lim = lim.min(Vector2i(Vector2(usable.size) * 0.92))
	return lim

## Puts [param content] in a scroll area filling [param dialog], so the dialog can be smaller
## than what it shows (a small screen, a big editor scale). [method popup_fitted] sizes it.
static func scroll_content(dialog: AcceptDialog, content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	dialog.add_child(scroll)
	dialog.set_meta(&"mds_scroll", scroll)
	# Sized by popup_fitted: wrapping its content would shrink it to the buttons.
	dialog.wrap_controls = false
	return scroll

## Pops [param dialog] up centred, [param width] px wide (times the editor scale) and as tall
## as its content, but never bigger than [method popup_limit]: what doesn't fit scrolls (give
## it a scroll area with [method scroll_content]).
static func popup_fitted(dialog: AcceptDialog, width: float) -> void:
	var parent := dialog.get_parent().get_window() if dialog.get_parent() else null
	var lim := popup_limit(parent)
	var w := mini(int(width * editor_scale()), lim.x)
	dialog.min_size = Vector2i(mini(int(200 * editor_scale()), lim.x), mini(int(120 * editor_scale()), lim.y))
	dialog.set_meta(&"mds_width", w)
	dialog.popup_centered(Vector2i(w, mini(int(240 * editor_scale()), lim.y)))
	fit_dialog_height(dialog)
	# Wrapped text only knows its height once the dialog has its width.
	fit_dialog_height.call_deferred(dialog)

## Makes [param dialog] as tall as its scrolled content needs, within [method popup_limit], and
## keeps it centred on the window it opened over.
static func fit_dialog_height(dialog: AcceptDialog) -> void:
	if not is_instance_valid(dialog) or not dialog.visible:
		return
	# get_meta() with a null default still complains when the key is missing.
	var scroll: ScrollContainer = dialog.get_meta(&"mds_scroll") if dialog.has_meta(&"mds_scroll") else null
	var parent := dialog.get_parent().get_window() if dialog.get_parent() else null
	var lim := popup_limit(parent)
	var want := Vector2i(int(dialog.get_meta(&"mds_width", dialog.size.x)), dialog.size.y)
	if scroll and scroll.get_child_count() > 0:
		var content := scroll.get_child(0) as Control
		var chrome := dialog.size.y - int(scroll.size.y)
		want.y = int(content.get_combined_minimum_size().y) + chrome + 8
	want = want.min(lim).max(dialog.min_size)
	# Centred over the window it opened over, inside that window when drawn in it, else on
	# the screen.
	var pos := dialog.position
	var bounds := Rect2i()
	if parent and dialog.is_embedded():
		bounds = Rect2i(Vector2i.ZERO, parent.size)
		pos = (parent.size - want) / 2
	elif parent:
		bounds = usable_screen_rect(parent)
		pos = parent.position + (parent.size - want) / 2
	var r := fit_rect(Rect2i(pos, want), bounds)
	dialog.position = r.position
	dialog.size = r.size

## The editor's display scale (1 outside the editor), for sizes set in code.
static func editor_scale() -> float:
	var ei: Object = Engine.get_singleton(&"EditorInterface") if Engine.is_editor_hint() and Engine.has_singleton(&"EditorInterface") else null
	return ei.get_editor_scale() if ei else 1.0

static func title(text: String, font_size := 15) -> Label:
	var l := label(text)
	l.add_theme_font_size_override("font_size", roundi(font_size * editor_scale()))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func field_line(grid: GridContainer, text: String, value: String, placeholder: String) -> LineEdit:
	grid.add_child(label(text))
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(edit)
	return edit

static func field_option(grid: GridContainer, text: String, values: PackedStringArray, value: String, empty_text: String) -> OptionButton:
	grid.add_child(label(text))
	var opt := OptionButton.new()
	for v in values:
		opt.add_item(v.capitalize() if not v.is_empty() else empty_text)
	opt.select(maxi(0, values.find(value)))
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(opt)
	return opt

## Commits on Enter or focus loss rather than per keystroke, so typing never triggers a
## refresh that would rebuild the field being edited.
static func commit_line(edit: LineEdit, commit: Callable) -> void:
	var last := [edit.text]
	var apply := func() -> void:
		if edit.text != last[0]:
			last[0] = edit.text
			commit.call(edit.text)
	edit.text_submitted.connect(func(_t: String) -> void: apply.call())
	edit.focus_exited.connect(apply)

## Lets a path field take a file dragged from the FileSystem dock (committing it).
static func path_drop(edit: LineEdit) -> void:
	edit.set_drag_forwarding(Callable(), func(_at: Vector2, d: Variant) -> bool:
		return d is Dictionary and d.get("type", "") == "files" and not Array(d.get("files", [])).is_empty(),
		func(_at: Vector2, d: Variant) -> void:
			edit.text = str(d.files[0])
			edit.text_submitted.emit(edit.text))

## A path field for a file of the project: typed in, dropped from the FileSystem dock, or picked
## with its button's file dialog, which shows the files [param filters] lets through ("*.tscn" or
## "*.glb, *.gltf ; 3D models"). [param commit] gets the new text; an empty field clears it.
static func file_field(grid: GridContainer, text: String, value: String, placeholder: String, filters: PackedStringArray, dialog_title: String, commit: Callable) -> LineEdit:
	grid.add_child(label(text))
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(edit)
	var pick := button("...", dialog_title)
	pick.pressed.connect(func() -> void:
		var d := EditorFileDialog.new()
		d.file_mode = EditorFileDialog.FILE_MODE_OPEN_FILE
		d.access = EditorFileDialog.ACCESS_RESOURCES
		d.title = MDSL10n.t(dialog_title)
		d.filters = filters
		if not edit.text.strip_edges().is_empty():
			d.current_path = edit.text.strip_edges()
		d.file_selected.connect(func(path: String) -> void: file_picked(edit, path))
		d.visibility_changed.connect(func() -> void:
			if not d.visible:
				d.queue_free())
		pick.add_child(d)
		d.popup_file_dialog())
	row.add_child(pick)
	grid.add_child(row)
	path_drop(edit)
	commit_line(edit, commit)
	return edit

## Puts [param path] in a [method file_field] and commits it, as its file dialog does.
static func file_picked(edit: LineEdit, path: String) -> void:
	edit.text = path
	edit.text_submitted.emit(path)

## A weather field ([MDSEnvironment]): typed in ("storm", "rain, fog(ground=1)"), a scene of
## effect nodes dropped on it, or picked from its menu of presets and effects. [param commit]
## gets the new text.
static func weather_field(grid: GridContainer, text: String, value: String, placeholder: String, commit: Callable) -> LineEdit:
	grid.add_child(label(text))
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.tooltip_text = "Weather and effects: presets (storm, sandstorm, blizzard...), effects (rain, fog(ground=1), dust_storm(blows_toward=left)...), comma-separated, or a .tscn of effect nodes. none: no weather"
	row.add_child(edit)
	var menu := menu_button("+", "Pick a weather preset, or add an effect")
	var popup := menu.get_popup()
	popup.add_separator("Presets")
	for id in MDSEnvironment.PRESETS:
		popup.add_icon_item(MDSEnvironment.icon(id), MDSEnvironment.display_name(id))
		popup.set_item_metadata(popup.item_count - 1, ["preset", id])
		popup.set_item_tooltip(popup.item_count - 1, MDSEnvironment.describe(id))
	popup.add_separator("Add an effect")
	for id in MDSEnvironment.ambient_ids():
		popup.add_icon_item(MDSEnvironment.icon(id), MDSEnvironment.display_name(id))
		popup.set_item_metadata(popup.item_count - 1, ["effect", id])
		popup.set_item_tooltip(popup.item_count - 1, MDSEnvironment.describe(id))
	popup.add_separator()
	popup.add_item("None (no weather here)")
	popup.set_item_metadata(popup.item_count - 1, ["none", ""])
	popup.add_item("Clear")
	popup.set_item_metadata(popup.item_count - 1, ["clear", ""])
	popup.index_pressed.connect(func(i: int) -> void:
		var m: Variant = popup.get_item_metadata(i)
		if not m is Array:
			return
		var current := edit.text.strip_edges()
		match str(m[0]):
			"preset":
				edit.text = m[1]
			"effect":
				edit.text = m[1] if current.is_empty() or MDSEnvironment.is_none(current) else "%s, %s" % [current, m[1]]
			"none":
				edit.text = "none"
			"clear":
				edit.text = ""
		edit.text_submitted.emit(edit.text))
	row.add_child(menu)
	grid.add_child(row)
	path_drop(edit)
	commit_line(edit, commit)
	return edit

## A parallax background field: a preset picked from its menu, typed in, or a scene of an
## [MDSParallaxBackground] dropped on it. [param commit] gets the new text.
## A Look field (MDS-SRP): a ready-made Look id (spirit_forest, ember_depths...) or an
## MDSPipelineAsset .tres, with a menu of the Looks. Empty inherits, none turns the pipeline off.
static func look_field(grid: GridContainer, text: String, value: String, placeholder: String, commit: Callable) -> LineEdit:
	grid.add_child(label(text))
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.tooltip_text = "The render pipeline's Look (MDS-SRP: glow, light shafts, heat haze, color grade): a ready-made one (%s) or an MDSPipelineAsset .tres. none: no pipeline here" % ", ".join(PackedStringArray(MDSLooks.LOOKS.keys()))
	row.add_child(edit)
	var menu := menu_button("+", "Pick a Look: a ready-made one, or one of the project's Look files")
	var popup := menu.get_popup()
	# Built as it opens, so Look files made meanwhile are in it.
	popup.about_to_popup.connect(func() -> void: _fill_look_menu(popup))
	popup.index_pressed.connect(func(i: int) -> void:
		var v: Variant = popup.get_item_metadata(i)
		if v == null:
			return
		edit.text = str(v)
		edit.text_submitted.emit(edit.text))
	row.add_child(menu)
	grid.add_child(row)
	path_drop(edit)
	commit_line(edit, commit)
	return edit

## The Look field's menu: the ready-made Looks, the project's Look files, none, clear.
static func _fill_look_menu(popup: PopupMenu) -> void:
	popup.clear()
	popup.add_separator("Ready-made Looks")
	for id: String in MDSLooks.LOOKS:
		popup.add_item(id.capitalize())
		popup.set_item_metadata(popup.item_count - 1, id)
		popup.set_item_tooltip(popup.item_count - 1, MDSLooks.LOOKS[id])
	popup.add_separator("Your Looks")
	var files := MDSLooks.find_in_project()
	for path in files:
		popup.add_item(path.get_file().get_basename().capitalize())
		popup.set_item_metadata(popup.item_count - 1, path)
		popup.set_item_tooltip(popup.item_count - 1, path)
	if files.is_empty():
		popup.add_item("No Look files yet")
		popup.set_item_disabled(popup.item_count - 1, true)
		popup.set_item_tooltip(popup.item_count - 1, "Make one: in the FileSystem dock, duplicate a Look from addons/MetroidvaniaDeveloperSystem/rendering/presets/ into your own folder, or Create New > Resource > MDSPipelineAsset")
	popup.add_separator()
	popup.add_item("None (no pipeline here)")
	popup.set_item_metadata(popup.item_count - 1, "none")
	popup.add_item("Clear")
	popup.set_item_metadata(popup.item_count - 1, "")

static func parallax_field(grid: GridContainer, text: String, value: String, placeholder: String, commit: Callable) -> LineEdit:
	grid.add_child(label(text))
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.tooltip_text = "Parallax background: a preset (dusk_mountains, misty_forest, ruined_city...), with a foreground in front of the room if you like (parallax(preset=misty_forest, foreground=foliage); foreground alone: parallax(preset=none, foreground=mist)), or a .tscn holding an MDSParallaxBackground with your layers. none: no background"
	row.add_child(edit)
	var menu := menu_button("+", "Pick a parallax background preset")
	var popup := menu.get_popup()
	for i in range(1, MDSParallaxBackground.PRESET_IDS.size()):
		if MDSParallaxBackground.PRESET_IDS[i] == "none":
			continue
		popup.add_icon_item(MDSEnvironment.icon("parallax"), MDSParallaxBackground.PRESET_NAMES[i])
		popup.set_item_metadata(popup.item_count - 1, MDSParallaxBackground.PRESET_IDS[i])
	# A foreground in front of the room, with the background picked (or alone).
	popup.add_separator("In front of the room")
	for i in range(2, MDSParallaxBackground.FOREGROUND_IDS.size()):
		popup.add_icon_item(MDSEnvironment.icon("parallax"), "Foreground: " + MDSParallaxBackground.FOREGROUND_NAMES[i])
		popup.set_item_metadata(popup.item_count - 1, "fg:" + MDSParallaxBackground.FOREGROUND_IDS[i])
	popup.add_item("No foreground")
	popup.set_item_metadata(popup.item_count - 1, "fg:none")
	popup.add_separator()
	popup.add_item("None (no background here)")
	popup.set_item_metadata(popup.item_count - 1, "none")
	popup.add_item("Clear")
	popup.set_item_metadata(popup.item_count - 1, "")
	# Backgrounds imported from numbered folders (and the Painted Parallax pack's), listed as the
	# menu opens, and the import itself.
	var fixed := popup.item_count
	popup.about_to_popup.connect(func() -> void:
		while popup.item_count > fixed:
			popup.remove_item(popup.item_count - 1)
		var scenes := MDSParallaxImport.library()
		popup.add_separator("Parallax backgrounds" if not scenes.is_empty() else "")
		for path in scenes:
			popup.add_icon_item(MDSEnvironment.icon("parallax"), MDSParallaxImport.display_name(path))
			popup.set_item_metadata(popup.item_count - 1, path)
			popup.set_item_tooltip(popup.item_count - 1, path)
		if Engine.is_editor_hint():
			popup.add_item("Import numbered folder...")
			popup.set_item_metadata(popup.item_count - 1, "import:"))
	popup.index_pressed.connect(func(i: int) -> void:
		var picked := str(popup.get_item_metadata(i))
		if picked == "import:":
			var dialog := MDSParallaxImportDialog.new()
			edit.add_child(dialog)
			dialog.set_open_tester(false)
			dialog.imported.connect(func(path: String, _test: bool) -> void:
				var fg := MDSParallaxBackground.foreground_of(edit.text)
				edit.text = MDSParallaxBackground.with_foreground(path, fg) if not fg.is_empty() else path
				edit.text_submitted.emit(edit.text))
			dialog.visibility_changed.connect(func() -> void:
				if not dialog.visible:
					dialog.queue_free.call_deferred())
			dialog.open()
			return
		if picked.begins_with("fg:"):
			edit.text = MDSParallaxBackground.with_foreground(edit.text, picked.trim_prefix("fg:"))
		elif picked.is_empty() or picked == "none":
			edit.text = picked
		else:
			# A background keeps the foreground already there.
			var fg := MDSParallaxBackground.foreground_of(edit.text)
			edit.text = MDSParallaxBackground.with_foreground(picked, fg) if not fg.is_empty() else picked
		edit.text_submitted.emit(edit.text))
	row.add_child(menu)
	grid.add_child(row)
	path_drop(edit)
	commit_line(edit, commit)
	return edit

## An animated background field: a style picked from its menu (or typed in, with settings in
## parentheses if you like: aurora(blur=0.8)), or a scene of an [MDSAnimatedBackground]
## dropped on it. [param commit] gets the new text.
static func background_field(grid: GridContainer, text: String, value: String, placeholder: String, commit: Callable) -> LineEdit:
	grid.add_child(label(text))
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = placeholder
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.tooltip_text = "Animated background, soft and out of focus, drawn by a shader: a style (bokeh, aurora, nebula, blood_moon...), with settings if you like (aurora(blur=0.8, speed=0.5)); creatures (bees, spiders, songbirds, bats, jellyfish, owls...); giant machinery (clockwork, giant_wheels, clock_faces... for castles; turbines, reactor_cores, specimen_tanks... for alien stations); a style and creatures or machinery (blood_moon, bats; storm_clouds, castle_spires); or a .tscn holding an MDSAnimatedBackground, MDSCreatures or MDSMachineryBackground. none: no background"
	row.add_child(edit)
	var menu := menu_button("+", "Pick an animated background style")
	var popup := menu.get_popup()
	for boss in [false, true]:
		if boss:
			popup.add_separator("For boss rooms")
		for i in MDSAnimatedBackground.STYLE_IDS.size():
			var id := MDSAnimatedBackground.STYLE_IDS[i]
			if MDSAnimatedBackground.is_boss_style(id) != boss:
				continue
			popup.add_icon_item(background_icon(id), MDSAnimatedBackground.STYLE_NAMES[i])
			popup.set_item_metadata(popup.item_count - 1, id)
			popup.set_item_tooltip(popup.item_count - 1, MDSAnimatedBackground.STYLE_INFO[i])
	popup.add_separator("Creatures (boss rooms)")
	for i in MDSCreatures.CREATURE_IDS.size():
		var id := MDSCreatures.CREATURE_IDS[i]
		popup.add_icon_item(creature_icon(id), MDSCreatures.CREATURE_NAMES[i])
		popup.set_item_metadata(popup.item_count - 1, ["creature", id])
		popup.set_item_tooltip(popup.item_count - 1, MDSCreatures.CREATURE_INFO[i] + ". Added to a style already in the field, they fly in front of it")
	popup.add_check_item("Each on its own (not as a swarm)")
	popup.set_item_metadata(popup.item_count - 1, "individual")
	popup.set_item_checked(popup.item_count - 1, value.contains("movement=individual"))
	popup.set_item_tooltip(popup.item_count - 1, "The creatures in the field go each their own way: every one wanders to places of its own, in its own direction and at its own pace, instead of moving as a swarm, a flock or a school (movement=individual). For bees, wasps, lumaflies, small birds, firebirds, crows and glowfish; the others go their own ways anyway")
	for gothic in [true, false]:
		popup.add_separator("Gothic machinery (Castlevania-style castles)" if gothic else "Sci-fi machinery (Metroid-style stations)")
		for i in MDSMachineryBackground.MACHINE_IDS.size():
			if (i < MDSMachineryBackground.GOTHIC_COUNT) != gothic:
				continue
			var id := MDSMachineryBackground.MACHINE_IDS[i]
			popup.add_icon_item(machine_icon(id), MDSMachineryBackground.MACHINE_NAMES[i])
			popup.set_item_metadata(popup.item_count - 1, ["machine", id])
			popup.set_item_tooltip(popup.item_count - 1, MDSMachineryBackground.MACHINE_INFO[i] + ". Added to a style already in the field, it shows in front of it")
	popup.add_separator()
	popup.add_item("None (no background here)")
	popup.set_item_metadata(popup.item_count - 1, "none")
	popup.add_item("Clear")
	popup.set_item_metadata(popup.item_count - 1, "")
	var individual := popup.item_count
	for k in popup.item_count:
		if str(popup.get_item_metadata(k)) == "individual":
			individual = k
	popup.index_pressed.connect(func(i: int) -> void:
		var m: Variant = popup.get_item_metadata(i)
		if str(m) == "individual":
			popup.set_item_checked(i, not popup.is_item_checked(i))
			edit.text = creatures_individual(edit.text, popup.is_item_checked(i))
			edit.text_submitted.emit(edit.text)
			return
		if m is Array:
			# A creature or a machine: on its own, or after the style already there.
			var current := edit.text.strip_edges()
			var keep: PackedStringArray = []
			for t in MDSEnvironment.split_list(current):
				if MDSEnvironment._background_kind(t) == "style":
					keep.append(t.strip_edges())
			keep.append(str(m[1]))
			edit.text = ", ".join(keep)
			if m[0] == "creature" and popup.is_item_checked(individual):
				edit.text = creatures_individual(edit.text, true)
		else:
			edit.text = str(m)
		edit.text_submitted.emit(edit.text))
	row.add_child(menu)
	grid.add_child(row)
	path_drop(edit)
	commit_line(edit, commit)
	return edit

## Background field text [param text] with its creatures going each their own way
## ([param on]: [code]bats(movement=individual)[/code]) or together ([member MDSCreatures.movement]).
static func creatures_individual(text: String, on: bool) -> String:
	var out: PackedStringArray = []
	for t in MDSEnvironment.split_list(text):
		if MDSEnvironment._background_kind(t) != "creature":
			out.append(t.strip_edges())
			continue
		var parts := MDSEnvironment._head_args(t)
		var args: PackedStringArray = []
		for a in str(parts[1]).split(",", false):
			if not a.strip_edges().begins_with("movement"):
				args.append(a.strip_edges())
		if on:
			args.append("movement=individual")
		out.append(parts[0] + ("(%s)" % ", ".join(args) if not args.is_empty() else ""))
	return ", ".join(out)

## A small picture of a creature: its glow over its habitat's dark.
static func creature_icon(id: String, size := 16) -> Texture2D:
	var key := "creature:" + id
	if _type_icons.has(key):
		return _type_icons[key]
	var look: Dictionary = MDSCreatures.LOOKS.get(id, MDSCreatures.LOOKS.bees)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var dots := [Vector2(0.3, 0.35), Vector2(0.68, 0.3), Vector2(0.5, 0.7)]
	for y in size:
		for x in size:
			var uv := Vector2((x + 0.5) / size, (y + 0.5) / size)
			var c: Color = (look.back_color_b as Color).lerp(look.back_color_a, uv.y)
			for d in dots:
				var k := clampf(1.0 - uv.distance_to(d) / 0.22, 0.0, 1.0)
				c = c.lerp(look.glow_color, k * k)
				if uv.distance_to(d) < 0.07:
					c = (look.body_color as Color).lerp(look.glow_color, 0.4)
			c.a = 1.0
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_type_icons[key] = tex
	return tex

## A small picture of a machinery background: its haze, a dark cogwheel, its light.
static func machine_icon(id: String, size := 16) -> Texture2D:
	var key := "machine:" + id
	if _type_icons.has(key):
		return _type_icons[key]
	var look: Dictionary = MDSMachineryBackground.LOOKS.get(id, MDSMachineryBackground.LOOKS.clockwork)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var uv := Vector2((x + 0.5) / size, (y + 0.5) / size)
			var c: Color = (look.back_top as Color).lerp(look.back_bottom, uv.y)
			var p := uv - Vector2(0.45, 0.55)
			var r := p.length()
			var teeth := 0.3 + 0.05 * signf(sin(atan2(p.y, p.x) * 8.0))
			if r < teeth and r > 0.1:
				c = (look.metal_color as Color).lerp(look.accent_color, 0.35)
			var k := clampf(1.0 - uv.distance_to(Vector2(0.78, 0.24)) / 0.22, 0.0, 1.0)
			c = c.lerp(look.light_color, k * k * 0.9)
			c.a = 1.0
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_type_icons[key] = tex
	return tex

## A small picture of an animated background style: its sky, a light and an accent.
static func background_icon(id: String, size := 16) -> Texture2D:
	var key := "bg:" + id
	if _type_icons.has(key):
		return _type_icons[key]
	var look: Dictionary = MDSAnimatedBackground.LOOKS.get(id, MDSAnimatedBackground.LOOKS.bokeh)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var spots := [[Vector2(0.32, 0.38), 0.3, look.color_c], [Vector2(0.7, 0.68), 0.24, look.color_d], [Vector2(0.72, 0.26), 0.14, look.color_c]]
	for y in size:
		for x in size:
			var uv := Vector2((x + 0.5) / size, (y + 0.5) / size)
			var c: Color = (look.color_b as Color).lerp(look.color_a, uv.y)
			for s in spots:
				var k := clampf(1.0 - uv.distance_to(s[0]) / float(s[1]), 0.0, 1.0)
				c = c.lerp(s[2], k * k * 0.85)
			c.a = 1.0
			img.set_pixel(x, y, c)
	var tex := ImageTexture.create_from_image(img)
	_type_icons[key] = tex
	return tex

## Fields describing the player for the room checks ([code]settings.player[/code], see
## [constant MDSRoomCheck.PLAYER_DEFAULTS]). [param apply] gets the whole new dictionary on
## every change. Max jump height and jump velocity are two views of one value.
static func player_fields(grid: GridContainer, current: Dictionary, apply: Callable) -> void:
	var d := MDSRoomCheck.PLAYER_DEFAULTS.duplicate()
	d.merge(current, true)
	var state := [d]
	var size_edit := field_line(grid, "Player size", "%dx%d" % [int(d.size[0]), int(d.size[1])], "32x64")
	size_edit.tooltip_text = "Width x height of the player's collision box (px), for the room checks' climb test and openings"
	commit_line(size_edit, func(t: String) -> void:
		var parts := t.split("x")
		if parts.size() == 2 and parts[0].to_float() > 0 and parts[1].to_float() > 0:
			state[0].size = [parts[0].to_float(), parts[1].to_float()]
			apply.call(state[0].duplicate()))
	var vel_edit := field_line(grid, "Jump velocity (px/s)", str(d.jump_velocity), "700")
	var grav_edit := field_line(grid, "Gravity (px/s²)", str(d.gravity), "900")
	var height_edit := field_line(grid, "Max jump height (px)", str(int(MDSRoomCheck.max_jump_height(d.jump_velocity, d.gravity))), "")
	height_edit.tooltip_text = "How high a jump rises: v² / 2g. Editing it sets the jump velocity"
	var refresh_height := func() -> void:
		height_edit.text = str(int(MDSRoomCheck.max_jump_height(float(state[0].jump_velocity), float(state[0].gravity))))
	commit_line(vel_edit, func(t: String) -> void:
		state[0].jump_velocity = absf(t.to_float())
		refresh_height.call()
		apply.call(state[0].duplicate()))
	commit_line(grav_edit, func(t: String) -> void:
		state[0].gravity = maxf(1.0, t.to_float())
		refresh_height.call()
		apply.call(state[0].duplicate()))
	commit_line(height_edit, func(t: String) -> void:
		state[0].jump_velocity = snappedf(sqrt(2.0 * float(state[0].gravity) * maxf(1.0, t.to_float())), 0.1)
		vel_edit.text = str(state[0].jump_velocity)
		apply.call(state[0].duplicate()))
	var run_edit := field_line(grid, "Run speed (px/s)", str(d.run_speed), "300")
	commit_line(run_edit, func(t: String) -> void:
		state[0].run_speed = maxf(1.0, t.to_float())
		apply.call(state[0].duplicate()))
	var head_edit := field_line(grid, "Head clearance (px)", str(d.head_clearance), "90")
	head_edit.tooltip_text = "Room the player needs above a platform to stand and jump"
	commit_line(head_edit, func(t: String) -> void:
		state[0].head_clearance = maxf(0.0, t.to_float())
		apply.call(state[0].duplicate()))

## Small square icon in the room type's color.
static func type_icon(type: String) -> Texture2D:
	if _type_icons.has(type):
		return _type_icons[type]
	var tex := color_icon(MDSMapCanvas.TYPE_COLORS.get(type, MDSMapCanvas.TYPE_COLORS[""]))
	_type_icons[type] = tex
	return tex

static func color_icon(color: Color, size := 12) -> Texture2D:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)
