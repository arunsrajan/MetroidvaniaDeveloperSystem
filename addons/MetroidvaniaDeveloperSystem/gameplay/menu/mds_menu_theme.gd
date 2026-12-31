@tool
class_name MDSMenuTheme
extends Resource
## A look for everything the kit shows a player: the pause menu's Map and Inventory tabs and the tabs
## beside them, and with [member whole_game] the health bar, the boss's, the dialogue box, the shop,
## the title and its options, notices, prompts and names of areas. Colors, type, frames, what the
## screen and the panel are made of, what fills the bars, how rooms are drawn on the map and how the
## items are laid out.
##
## The game's developer picks one, in the World panel (Scenes > Menu themes...) or with the world
## setting [constant SETTING], and the game shows that one: nothing in the game lets the player
## change it. A game with none has the kit's own look. The kit ships templates for 2D games
## ([constant TEMPLATE_DIRS]) and MDS 2.5D more for 2.5D games; copy one to change it, or make a new
## one of this resource.
## [codeblock]
## world.set_setting(MDSMenuTheme.SETTING, "res://menu_themes/my_theme.tres")
## pause_menu.menu_theme = preload("res://menu_themes/my_theme.tres") # this menu's own
## [/codeblock]

## The world setting that names the game's theme (a [code].tres[/code]'s path; empty: none).
const SETTING := "menu_theme"
## Where the templates are: the kit's, then the ones MDS 2.5D adds when it is in the project.
const TEMPLATE_DIRS: PackedStringArray = ["res://addons/MetroidvaniaDeveloperSystem/gameplay/menu/themes", "res://addons/MDS25D/menu_themes"]
## Where the dialog keeps the themes a developer makes.
const OWN_DIR := "res://menu_themes"

enum MadeFor { GAMES_2D, GAMES_25D }
## What the screen or the panel is made of ([code]mds_menu_surface.gdshader[/code]).
enum Surface { PLAIN, PARCHMENT, MASONRY, WOOD, SCANNER, PIXELS, PALACE_TILES, CUT_PAPER, BRASS, CRYSTAL, CITY }
## How rooms are drawn on the map.
enum Rooms {
	FLAT, ## Plain shapes with a border
	INK, ## Watercolor in an inked outline, hatched outside
	STAINED_GLASS, ## Panes of glass in lead
	GROWN, ## Soft rounded hollows with a glowing rim
	WIRE, ## A scanner's outlines, corners marked
	PIXEL, ## Blocks with a lit and a dark side
	RELIEF, ## Slabs carved out of stone, raised
	PAPER, ## Sheets of cut paper, stacked
	PLATES, ## Enamel on brass plates, joined by pipes
	CRYSTAL, ## Clear prisms, lit from inside
	HOLOGRAM, ## Outlines floating over one another
}
## How the inventory lays its items out.
enum Layout {
	LIST, ## A row each
	GRID, ## Places in rows, by category
	HONEYCOMB, ## Places in rows that interlock
	SHELVES, ## Standing on a shelf for each category
	CARDS, ## A card each
	CAROUSEL, ## In one line, the picked one in front
	ORBIT, ## In a circle seen from above, the picked one in front
}
## Where the picked item's picture and description are.
enum Details { RIGHT, LEFT, BOTTOM }
enum PlayerMark { PIN, COMPASS, FLAME, LIGHT, RETICLE, PIXEL_FACE, STAR, PENNANT, GEAR, PRISM, CHEVRON }
enum Tabs { LEFT, CENTER, RIGHT }

@export_group("Theme")
@export var title := "My theme"
## The type of game it suits, as the gallery says it.
@export var suits := ""
@export var made_for := MadeFor.GAMES_2D

@export_group("Colors")
@export var text := Color(0.93, 0.91, 0.86)
@export var text_dim := Color(0.70, 0.68, 0.64)
## Headings and what is picked out.
@export var accent := Color(0.95, 0.82, 0.5)
@export var panel := Color(0.07, 0.07, 0.1, 0.95)
@export var panel_tone := Color(0.14, 0.13, 0.18)
@export var panel_glow := Color(0.95, 0.82, 0.5)
## Behind the panel, over the game.
@export var screen := Color(0.03, 0.03, 0.05)
@export var screen_tone := Color(0.10, 0.10, 0.14)
@export var screen_glow := Color(0.95, 0.82, 0.5)
@export var button := Color(0.16, 0.15, 0.2)
@export var button_text := Color(0.93, 0.91, 0.86)
@export var tab := Color(0.12, 0.12, 0.15)
@export var tab_text := Color(0.72, 0.70, 0.66)
@export var tab_open := Color(0.24, 0.21, 0.16)
@export var tab_open_text := Color(0.95, 0.82, 0.5)
## An item's place and the line around it.
@export var slot := Color(0.12, 0.12, 0.16)
@export var slot_line := Color(1, 1, 1, 0.16)
## The pictures of items without an icon.
@export var item := Color(0.80, 0.72, 0.55)
@export var item_accent := Color(0.85, 0.45, 0.35)
## Around whatever has the focus (keyboard and gamepad).
@export var focus := Color(1.0, 0.86, 0.45)

@export_group("Type")
## Tabs, headings and names on the map. Letters it lacks come from the player's system fonts.
@export var title_font: Font
@export var body_font: Font
@export_range(12, 40) var title_size := 20
@export_range(12, 32) var body_size := 18
## Tabs and headings in capitals.
@export var capitals := false

@export_group("Frames")
@export var panel_frame := MDSMenuArt.Frame.ROUND
@export var tab_frame := MDSMenuArt.Frame.ROUND
@export var button_frame := MDSMenuArt.Frame.ROUND
@export var slot_frame := MDSMenuArt.Frame.ROUND
@export_range(0, 60) var corner := 8.0
## The border of the panel and the open tab.
@export var line := Color(0.95, 0.82, 0.5, 0.55)
@export_range(0, 12) var line_width := 2.0
## A second, thinner line inside it.
@export var double_line := false
@export var ornament := MDSMenuArt.Ornament.NONE
@export var ornament_color := Color(0.95, 0.82, 0.5)
@export_range(6, 60) var ornament_size := 16.0
## How far the panel, buttons and items stand out (px): 0 is flat.
@export_range(0, 24) var depth := 0.0
@export var depth_color := Color(0.0, 0.0, 0.0, 0.7)
@export_range(0.0, 1.0) var shadow := 0.4
@export var tabs := Tabs.LEFT

@export_group("Surface")
@export var screen_surface := Surface.PLAIN
@export var panel_surface := Surface.PLAIN
## How strongly the surfaces show.
@export_range(0.0, 1.0) var screen_strength := 1.0
@export_range(0.0, 1.0) var panel_strength := 1.0
## How much of the game the screen hides (1: all of it).
@export_range(0.0, 1.0) var screen_cover := 0.94
## How fast they move (0: still).
@export_range(0.0, 1.0) var motion := 1.0

@export_group("In the game")
## The whole game wears it: health, dialogue, shop, title, notices and prompts. Off: only the pause
## menu does, and the rest keeps the kit's own look.
@export var whole_game := true
## What fills the health, mana and boss bars.
@export var bar_surface := Surface.PLAIN
@export var bar_frame := MDSMenuArt.Frame.HEX
## The place of a bar, where there is nothing left.
@export var bar_empty := Color(0.08, 0.07, 0.1, 0.9)
## Health, from its beginning to its end.
@export var health_deep := Color(0.62, 0.12, 0.17)
@export var health := Color(0.92, 0.32, 0.29)
## What a hit just took, before it drains away.
@export var health_lost := Color(1.0, 0.86, 0.62)
## Health when little is left.
@export var health_low := Color(1.0, 0.24, 0.16)
@export var mana_deep := Color(0.17, 0.3, 0.62)
@export var mana := Color(0.5, 0.72, 1.0)
@export var boss_deep := Color(0.42, 0.08, 0.2)
@export var boss := Color(0.82, 0.24, 0.3)
## The player's mark on the map also stands at the head of the health bar.
@export var show_emblem := true

@export_group("Map")
@export var rooms := Rooms.FLAT
## The areas' own colors, made to fit the theme: how much color, how light, and a color they all
## go toward.
@export_range(0.0, 1.5) var room_saturation := 1.0
@export_range(0.1, 1.0) var room_lightness := 0.6
@export var room_mix := Color(0.5, 0.5, 0.5)
@export_range(0.0, 1.0) var room_mix_amount := 0.0
@export var room_line := Color(0.02, 0.02, 0.03)
## How thick rooms are, seen from a little above (px, zoomed all the way out: less).
@export_range(0, 40) var room_depth := 0.0
## Doorways between rooms.
@export var show_doors := true
## A check mark in each room explored. (Rooms on a map only are drawn fainter either way.)
@export var show_checks := false
@export var player_mark := PlayerMark.PIN
@export var player_color := Color(1.0, 0.42, 0.32)

@export_group("Inventory")
@export var layout := Layout.LIST
@export var slot_size := Vector2(84, 84)
## Names under (or beside) the items. The picked one's name always shows in the details.
@export var show_names := true
## Empty places to the end of the row (the grid and the honeycomb).
@export var empty_places := false
@export var details := Details.RIGHT
@export var pictures := MDSMenuArt.IconLook.SHADED

static var _loaded: Dictionary = {}
var _theme: Theme
var _theme_key := 0

# --- Finding themes -----------------------------------------------------------------------------

## The theme in [param path], null when there is none (a missing file says so once).
static func load_from(path: String) -> MDSMenuTheme:
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		if not _loaded.has(path):
			_loaded[path] = true
			push_warning("MDS: the menu theme %s is not there; the menus keep their own look." % path)
		return null
	return load(path) as MDSMenuTheme

## Whether [param path] is a menu theme's file.
static func is_theme(path: String) -> bool:
	return not path.is_empty() and ResourceLoader.exists(path) and load(path) is MDSMenuTheme

## The theme picked for the game of [param world], null when none is.
static func of_world(world: MDSWorld) -> MDSMenuTheme:
	return load_from(str(world.get_setting(SETTING, ""))) if world else null

## The templates in the project: their paths, 2D games' first.
static func templates() -> PackedStringArray:
	var out := PackedStringArray()
	for dir in TEMPLATE_DIRS:
		out.append_array(_in(dir))
	return out

## The developer's own themes in [constant OWN_DIR].
static func own() -> PackedStringArray:
	return _in(OWN_DIR)

static func _in(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with(".tres") or f.ends_with(".res"):
			out.append(dir.path_join(f))
	out.sort()
	return out

## A theme of the developer's own like this one, called [param as_title], not saved yet
## ([method free_path]).
func copied(as_title := "") -> MDSMenuTheme:
	var copy := duplicate() as MDSMenuTheme
	copy.title = as_title if not as_title.is_empty() else "My " + title.trim_prefix("My ") # l10n: skip
	return copy

## A file in [constant OWN_DIR] named after this theme that isn't there yet.
func free_path() -> String:
	var base := title.to_lower().validate_filename().replace(" ", "_").replace("'", "")
	var p := OWN_DIR.path_join(base + ".tres")
	var n := 2
	while FileAccess.file_exists(p):
		p = OWN_DIR.path_join("%s_%d.tres" % [base, n])
		n += 1
	return p

## The theme everything outside the pause menu wears in the game [param node] is in: its world's, when
## that is for the [member whole_game], else null (the kit's own look).
static func of_game(node: Node) -> MDSMenuTheme:
	var game := MDSGameplayUi.game_for(node)
	var look := of_world(game.world) if game else null
	return look if look and look.whole_game else null

# --- What it gives ------------------------------------------------------------------------------

## [param heading] as tabs and headings write it.
func heading(words: String) -> String:
	return words.to_upper() if capitals else words

func get_title_font() -> Font:
	return title_font if title_font else ThemeDB.fallback_font

func get_body_font() -> Font:
	return body_font if body_font else ThemeDB.fallback_font

## An area's [param color] as this theme's map shows it.
func room_color(color: Color) -> Color:
	var c := Color.from_hsv(color.h, clampf(color.s * room_saturation, 0.0, 1.0), clampf(lerpf(room_lightness, color.v, 0.25), 0.0, 1.0))
	return c.lerp(room_mix, room_mix_amount)

func _box(frame: MDSMenuArt.Frame, fill: Color, border: Color, width: float, margin: Vector2, corner_px := -1.0) -> MDSMenuStyleBox:
	var b := MDSMenuStyleBox.new()
	b.frame = frame
	b.fill = fill
	b.border = border
	b.border_width = width
	b.corner = corner if corner_px < 0.0 else corner_px
	b.content_margin_left = margin.x
	b.content_margin_right = margin.x
	b.content_margin_top = margin.y
	b.content_margin_bottom = margin.y
	return b

## The panel's trim: its border, shadow and ornament (its face is [method make_surface]'s).
func panel_box() -> MDSMenuStyleBox:
	var b := _box(panel_frame, Color(0, 0, 0, 0), line, line_width, Vector2.ZERO)
	b.inner_gap = 6.0 + line_width if double_line else 0.0
	b.inner = Color(line, line.a * 0.55)
	b.ornament = ornament
	b.ornament_color = ornament_color
	b.ornament_size = ornament_size
	return b

## The frame of an item's place; [param picked] when it has the focus.
func slot_box(picked := false) -> MDSMenuStyleBox:
	var b := _box(slot_frame, slot, slot_line, maxf(1.0, line_width * 0.75), Vector2(8, 8))
	b.depth = depth * 0.5
	b.side = depth_color
	if depth > 0.0:
		b.shadow = Color(0, 0, 0, shadow * 0.5)
		b.shadow_size = depth * 0.8
		b.shadow_offset = Vector2(0, depth * 0.4)
	if picked:
		b.fill = slot.lerp(focus, 0.16)
		b.border = focus
		b.border_width = maxf(2.5, line_width)
		b.lift = depth * 0.4
		b.shadow = Color(focus, 0.22)
		b.shadow_size = 8.0
		b.shadow_offset = Vector2.ZERO
	return b

## The small board under words in the world: prompts, what a body dropped.
func chip_box() -> MDSMenuStyleBox:
	var chip := button_frame
	if chip in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME, MDSMenuArt.Frame.CIRCLE]:
		chip = MDSMenuArt.Frame.PLATE
	var b := _box(chip, Color(panel, 0.93), line, maxf(1.2, line_width * 0.6), Vector2(16, 5) if chip in [MDSMenuArt.Frame.HEX, MDSMenuArt.Frame.SLANT] else Vector2(12, 5), minf(corner, 9.0))
	b.shadow = Color(0, 0, 0, shadow * 0.4)
	b.shadow_size = 4.0
	b.shadow_offset = Vector2(0, 2)
	b.depth = minf(depth * 0.3, 3.0)
	b.side = depth_color
	return b

## A material that draws what the screen ([param for_screen]) or the panel is made of.
func make_surface(for_screen: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/menu/mds_menu_surface.gdshader")
	m.set_shader_parameter(&"surface", int(screen_surface if for_screen else panel_surface))
	m.set_shader_parameter(&"base", screen if for_screen else Color(panel, 1.0))
	m.set_shader_parameter(&"tone", screen_tone if for_screen else panel_tone)
	m.set_shader_parameter(&"glow", screen_glow if for_screen else panel_glow)
	m.set_shader_parameter(&"strength", screen_strength if for_screen else panel_strength)
	m.set_shader_parameter(&"motion", motion)
	m.set_shader_parameter(&"cover", screen_cover if for_screen else panel.a)
	return m

func _signature() -> int:
	var values: Array = [MDSOptions.text_size]
	for p in get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.usage & PROPERTY_USAGE_STORAGE:
			var v: Variant = get(p.name)
			values.append(v.get_instance_id() if v is Object else v)
	return hash(values)

## The [Theme] the menu's controls take from it (made again after a change).
func get_theme() -> Theme:
	var key := _signature()
	if not _theme or key != _theme_key:
		_theme = _build()
		_theme_key = key
	return _theme

func _build() -> Theme:
	var t := Theme.new()
	t.default_font = get_body_font()
	t.default_font_size = MDSGameplayUi.font(body_size)
	var small := minf(corner, 12.0)
	var normal := _box(button_frame, button, slot_line, maxf(1.0, line_width * 0.5), Vector2(14, 7), small)
	normal.depth = depth * 0.35
	normal.side = depth_color
	normal.bevel = 1.5 if depth > 0.0 else 0.0
	var hover := normal.duplicate() as MDSMenuStyleBox
	hover.fill = button.lerp(focus, 0.18)
	hover.border = Color(focus, 0.7)
	var pressed := hover.duplicate() as MDSMenuStyleBox
	pressed.fill = button.lerp(focus, 0.34)
	pressed.border = focus
	var disabled := normal.duplicate() as MDSMenuStyleBox
	disabled.fill = Color(button, button.a * 0.45)
	var ring := _box(button_frame, Color(0, 0, 0, 0), focus, 3.0, Vector2(14, 7), small)
	ring.shadow = Color(focus, 0.0)
	for type in [&"Button", &"OptionButton", &"CheckButton", &"CheckBox"]:
		t.set_stylebox(&"normal", type, normal)
		t.set_stylebox(&"hover", type, hover)
		t.set_stylebox(&"pressed", type, pressed)
		t.set_stylebox(&"hover_pressed", type, pressed)
		t.set_stylebox(&"disabled", type, disabled)
		t.set_stylebox(&"focus", type, ring)
		t.set_color(&"font_color", type, button_text)
		t.set_color(&"font_hover_color", type, button_text)
		t.set_color(&"font_pressed_color", type, button_text)
		t.set_color(&"font_hover_pressed_color", type, button_text)
		t.set_color(&"font_focus_color", type, button_text)
		t.set_color(&"font_disabled_color", type, Color(button_text, 0.45))
	t.set_color(&"font_color", &"Label", text)
	t.set_constant(&"outline_size", &"Label", 0)
	t.set_constant(&"line_spacing", &"Label", 4)
	# The panel around the tabs' contents is drawn under them (MDSMenuSkin); this keeps its margins.
	var inside := StyleBoxEmpty.new()
	var keep := 18.0 + (8.0 if double_line else 0.0) + line_width
	inside.content_margin_left = keep + (20.0 if panel_frame in [MDSMenuArt.Frame.HEX, MDSMenuArt.Frame.SLANT] else (16.0 if ornament == MDSMenuArt.Ornament.TAPE else (8.0 if ornament == MDSMenuArt.Ornament.LEAVES else 0.0)))
	inside.content_margin_right = inside.content_margin_left
	inside.content_margin_top = keep + (6.0 if ornament == MDSMenuArt.Ornament.LEAVES else 0.0)
	inside.content_margin_bottom = keep
	t.set_stylebox(&"panel", &"TabContainer", inside)
	var tab_margin := Vector2(maxf(14.0, small * 0.9 + 6.0), 7)
	var closed := _box(tab_frame, tab, Color(line, line.a * 0.45), maxf(1.0, line_width * 0.6), tab_margin, small)
	closed.depth = depth * 0.3
	closed.side = depth_color
	var open := _box(tab_frame, tab_open, line, line_width, tab_margin, small)
	open.depth = depth * 0.5
	open.side = depth_color
	open.bevel = 1.5 if depth > 0.0 else 0.0
	var over := closed.duplicate() as MDSMenuStyleBox
	over.fill = tab.lerp(focus, 0.18)
	for b: MDSMenuStyleBox in [closed, over, open]:
		if tab_frame in [MDSMenuArt.Frame.ARCH, MDSMenuArt.Frame.DOME]:
			b.corner = 13.0
			b.content_margin_top = 13.0
			b.content_margin_bottom = 4.0
	t.set_stylebox(&"tab_selected", &"TabContainer", open)
	t.set_stylebox(&"tab_unselected", &"TabContainer", closed)
	t.set_stylebox(&"tab_hovered", &"TabContainer", over)
	t.set_stylebox(&"tab_disabled", &"TabContainer", closed)
	var tab_ring := _box(tab_frame, Color(0, 0, 0, 0), focus, 3.0, tab_margin, open.corner)
	t.set_stylebox(&"tab_focus", &"TabContainer", tab_ring)
	t.set_color(&"font_selected_color", &"TabContainer", tab_open_text)
	t.set_color(&"font_unselected_color", &"TabContainer", tab_text)
	t.set_color(&"font_hovered_color", &"TabContainer", tab_text)
	t.set_font(&"font", &"TabContainer", get_title_font())
	t.set_font_size(&"font_size", &"TabContainer", MDSGameplayUi.font(title_size))
	t.set_constant(&"side_margin", &"TabContainer", 14)
	t.set_stylebox(&"tabbar_background", &"TabContainer", StyleBoxEmpty.new())
	var board := _box(panel_frame if panel_frame != MDSMenuArt.Frame.ARCH else MDSMenuArt.Frame.CONCAVE, Color(panel, 0.97), line, line_width, Vector2(18, 16), minf(corner, 16.0))
	t.set_stylebox(&"panel", &"PanelContainer", board)
	t.set_stylebox(&"panel", &"Panel", board)
	t.set_constant(&"modulate_arrow", &"OptionButton", 1)
	var menu := StyleBoxFlat.new()
	menu.bg_color = Color(button, 1.0)
	menu.border_color = line
	menu.set_border_width_all(1)
	menu.set_content_margin_all(6)
	t.set_stylebox(&"panel", &"PopupMenu", menu)
	t.set_color(&"font_color", &"PopupMenu", button_text)
	t.set_color(&"font_hover_color", &"PopupMenu", button_text)
	var field := _box(MDSMenuArt.Frame.ROUND, slot, slot_line, 1.0, Vector2(8, 6), 3.0)
	var field_on := _box(MDSMenuArt.Frame.ROUND, slot, focus, 2.5, Vector2(8, 6), 3.0)
	for type in [&"LineEdit", &"TextEdit"]:
		t.set_stylebox(&"normal", type, field)
		t.set_stylebox(&"focus", type, field_on)
		t.set_color(&"font_color", type, text)
		t.set_color(&"font_placeholder_color", type, text_dim)
		t.set_color(&"caret_color", type, text)
	var track := _flat(Color(slot, 1.0), 3, 3)
	var filled := _flat(accent, 3, 3)
	t.set_stylebox(&"background", &"ProgressBar", track)
	t.set_stylebox(&"fill", &"ProgressBar", filled)
	t.set_stylebox(&"slider", &"HSlider", track)
	t.set_stylebox(&"grabber_area", &"HSlider", filled)
	t.set_stylebox(&"grabber_area_highlight", &"HSlider", filled)
	t.set_stylebox(&"focus", &"HSlider", _box(MDSMenuArt.Frame.ROUND, Color(0, 0, 0, 0), focus, 2.5, Vector2.ZERO, 3.0))
	t.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox(&"scroll", &"VScrollBar", _flat(Color(slot_line, 0.18), 4, 4))
	for state in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		t.set_stylebox(state, &"VScrollBar", _flat(Color(accent, 0.75 if state == &"grabber" else 1.0), 4, 4))
	return t

static func _flat(color: Color, radius: int, margin: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(margin)
	return b
