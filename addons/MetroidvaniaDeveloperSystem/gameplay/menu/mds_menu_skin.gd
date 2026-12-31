@tool
class_name MDSMenuSkin
extends Control
## Puts a menu theme ([MDSMenuTheme]) on tabs: what the screen is made of behind them, the panel
## they open on and its trim, and the [Theme] their controls take. [MDSPauseMenu] and the editor's
## preview both use it, so what the developer picks is what the player sees.

## Kept on a label: the kit color it was made with.
const ROLE := &"mds_menu_role"
const KIT_SIZE := &"mds_menu_size" ## the label's own font size, kept for when the theme goes
const SMALL := 16 ## the smallest text of a themed menu

var look: MDSMenuTheme
var tabs: TabContainer
var _screen: Control
var _under: Control
var _face: Control
var _trim: Control

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Dresses [param p_tabs] in [param theme_data]: put this node right before the tabs, in the same
## parent.
func setup(p_tabs: TabContainer, theme_data: MDSMenuTheme) -> void:
	tabs = p_tabs
	look = theme_data
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_screen = _layer(look.make_surface(true), _draw_screen)
	_under = _layer(null, _draw_under)
	_face = _layer(look.make_surface(false), _draw_face)
	_trim = _layer(null, _draw_trim)
	tabs.theme = look.get_theme()
	tabs.tab_alignment = [TabBar.ALIGNMENT_LEFT, TabBar.ALIGNMENT_CENTER, TabBar.ALIGNMENT_RIGHT][look.tabs]
	if not tabs.resized.is_connected(redraw):
		tabs.resized.connect(redraw)
	retint(tabs, look)
	redraw()

func _layer(material_used: Material, on_draw: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.material = material_used
	c.draw.connect(on_draw)
	add_child(c)
	return c

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		redraw()

func redraw() -> void:
	for c in get_children():
		(c as Control).queue_redraw()

## The panel the tabs open on, in this node's own place.
func panel_rect() -> Rect2:
	var top := tabs.get_tab_bar().size.y if tabs.is_inside_tree() else 40.0
	var r := Rect2(tabs.position - position + Vector2(0, top), tabs.size - Vector2(0, top))
	return r.grow_individual(0, -2, 0, -look.depth)

func _draw_screen() -> void:
	(_screen.material as ShaderMaterial).set_shader_parameter(&"area", size)
	RenderingServer.canvas_item_add_rect(_screen.get_canvas_item(), Rect2(Vector2.ZERO, size), Color.WHITE)

func _points() -> PackedVector2Array:
	return MDSMenuArt.frame_points(look.panel_frame, Rect2(Vector2.ZERO, panel_rect().size), look.corner)

func _draw_under() -> void:
	var rid := _under.get_canvas_item()
	var pts := MDSMenuArt.moved(_points(), panel_rect().position)
	if look.shadow > 0.0:
		MDSMenuArt.soft(rid, pts, Color(0, 0, 0, look.shadow * 0.30), 14.0, Vector2(0, 6.0 + look.depth))
	MDSMenuArt.sides(rid, pts, look.depth, look.depth_color)

func _draw_face() -> void:
	# Drawn from its own corner, which is where its surface starts.
	var r := panel_rect()
	_face.position = r.position
	(_face.material as ShaderMaterial).set_shader_parameter(&"area", r.size)
	RenderingServer.canvas_item_add_polygon(_face.get_canvas_item(), _points(), PackedColorArray([Color.WHITE]))

func _draw_trim() -> void:
	var b := look.panel_box()
	b.bevel = 2.5 if look.depth > 0.0 else 0.0
	b.draw(_trim.get_canvas_item(), panel_rect())

## Gives the labels and fields under [param root] theme [param theme_data]'s colors in place of the
## kit's own, headings its title font.
static func retint(root: Node, theme_data: MDSMenuTheme) -> void:
	for n in root.get_children():
		if n is MDSMenuInventory:
			continue
		if n is Label:
			tint_label(n, theme_data)
		elif n is Button:
			size_button(n, theme_data)
		elif n is LineEdit or n is TextEdit:
			for state in [&"normal", &"focus"]:
				(n as Control).remove_theme_stylebox_override(state)
		retint(n, theme_data)

## Gives button [param b] the size of [param theme_data]'s body text (null: its own back).
static func size_button(b: Button, theme_data: MDSMenuTheme) -> void:
	if not b.has_meta(KIT_SIZE):
		if not theme_data or not b.has_theme_font_size_override(&"font_size"):
			return
		b.set_meta(KIT_SIZE, b.get_theme_font_size(&"font_size"))
	var kit_size: int = b.get_meta(KIT_SIZE)
	b.add_theme_font_size_override(&"font_size", roundi(float(kit_size) * theme_data.body_size / MDSGameplayUi.BASE_FONT_SIZE) if theme_data else kit_size)

## Gives label [param l] the color its kit color stands for in [param theme_data] (null: its own back),
## and its size beside the theme's body text: a font drawn small gets a bigger one, and no line of
## help is left too small or too faint to read.
static func tint_label(l: Label, theme_data: MDSMenuTheme) -> void:
	if not l.has_meta(ROLE):
		if not l.has_theme_color_override(&"font_color"):
			return
		var c := l.get_theme_color(&"font_color")
		for role: Color in [MDSGameplayUi.GOLD, MDSGameplayUi.DIM, MDSGameplayUi.TEXT]:
			if c.is_equal_approx(role):
				l.set_meta(ROLE, role)
				break
		if not l.has_meta(ROLE):
			return
		l.set_meta(KIT_SIZE, l.get_theme_font_size(&"font_size"))
	var role: Color = l.get_meta(ROLE)
	var kit_size: int = l.get_meta(KIT_SIZE)
	var is_heading := role == MDSGameplayUi.GOLD
	if not theme_data:
		l.add_theme_color_override(&"font_color", role)
		l.add_theme_font_size_override(&"font_size", kit_size)
		if is_heading:
			l.remove_theme_font_override(&"font")
			l.uppercase = false
		return
	var quiet := theme_data.text_dim if kit_size >= MDSGameplayUi.font(SMALL) else theme_data.text.lerp(theme_data.text_dim, 0.3)
	l.add_theme_color_override(&"font_color", theme_data.accent if is_heading else (quiet if role == MDSGameplayUi.DIM else theme_data.text))
	var size_now := maxf(kit_size, MDSGameplayUi.font(SMALL)) * theme_data.body_size / MDSGameplayUi.BASE_FONT_SIZE
	l.add_theme_font_size_override(&"font_size", maxi(roundi(size_now), MDSGameplayUi.font(SMALL)))
	if is_heading:
		l.add_theme_font_override(&"font", theme_data.get_title_font())
		l.uppercase = theme_data.capitals

## The menu theme of the kit screen [param node] is in (its get_menu_theme()), null for none.
static func look_for(node: Node) -> MDSMenuTheme:
	var n := node
	while n:
		if n is Control and n.has_method(&"get_menu_theme"):
			return n.call(&"get_menu_theme")
		n = n.get_parent()
	return null

# --- Over the game ----------------------------------------------------------------------------------

## The ink of words that stand over the game itself in [param theme_data], not on a panel, and the
## outline that keeps them apart from it: [ink, outline]. A theme that writes dark on light turns
## the two around there.
static func world_ink(theme_data: MDSMenuTheme) -> Array[Color]:
	if theme_data.text.get_luminance() > 0.45:
		return [theme_data.text, Color(Color(theme_data.panel, 1.0).darkened(0.35), 0.9)]
	return [Color(theme_data.panel, 1.0).lightened(0.35), Color(theme_data.text.darkened(0.25), 0.92)]

## Writes label [param l], which stands over the game, as [param theme_data] does ([param strong]: with
## its title font and its headings' color); null gives it back its own look.
static func over_world(l: Label, theme_data: MDSMenuTheme, strong := false) -> void:
	if not theme_data:
		if l.has_meta(ROLE):
			tint_label(l, null)
			for c in [&"font_outline_color"]:
				l.remove_theme_color_override(c)
			l.remove_theme_constant_override(&"outline_size")
			l.remove_theme_font_override(&"font")
		return
	tint_label(l, theme_data)
	var ink := world_ink(theme_data)
	var light := theme_data.text.get_luminance() > 0.45
	l.add_theme_color_override(&"font_color", theme_data.accent if strong and light else ink[0])
	l.add_theme_color_override(&"font_outline_color", ink[1])
	l.add_theme_constant_override(&"outline_size", 6)
	l.add_theme_font_override(&"font", theme_data.get_title_font() if strong else theme_data.get_body_font())

## A prompt over something in the world ("Talk", "Read"), as the game's theme writes it: on a small
## board of its own, centred where [param l] stood. Without a theme it stays as it is.
static func dress_prompt(l: Label, node: Node) -> void:
	var theme_data := MDSMenuTheme.of_game(node)
	if theme_data and not l.has_meta(&"mds_prompt"):
		wear_prompt(l, theme_data)

## Writes [param l] as a prompt of [param theme_data].
static func wear_prompt(l: Label, theme_data: MDSMenuTheme) -> void:
	l.set_meta(&"mds_prompt", true)
	var b := theme_data.chip_box()
	l.add_theme_stylebox_override(&"normal", b)
	l.add_theme_font_override(&"font", theme_data.get_body_font())
	l.add_theme_font_size_override(&"font_size", MDSGameplayUi.font(maxi(14, theme_data.body_size - 3)))
	l.add_theme_color_override(&"font_color", theme_data.text)
	l.add_theme_constant_override(&"outline_size", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.z_index = maxi(l.z_index, 40)

## Puts themed prompt [param l] with the middle of its lower edge on [param at] (its parent's px).
## Does nothing to one without a theme.
static func place_prompt(l: Label, at: Vector2) -> void:
	if not l.has_meta(&"mds_prompt"):
		return
	l.size = Vector2.ZERO
	l.reset_size()
	l.position = at - Vector2(l.size.x * 0.5, l.size.y)
