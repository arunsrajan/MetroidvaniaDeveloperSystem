@tool
class_name MDS25DPiecePanel
extends VBoxContainer
## The pieces part of the 2.5D dock, under the biome ([MDS25DBiomePanel]): [b]Bake[/b] and
## [b]Unbake[/b] the room shown, and change one piece by hand. Click a piece in the picture to pick it; move, turn,
## lean or resize it, hide it, put another thing in its place, or lock it so that Shuffle and the biome's
## settings leave it alone. [b]Reset piece[/b] puts it back as it was made. Changes whose ground has gone
## are in the list too, to reset or keep. Each step is taken back with Ctrl+Z.

const _NONE := "As made"
const _SCENE := "A 3D scene..."
const NUMBERS := [
	["right", "Right (px)", -4096.0, 4096.0, 1.0, "Moves it right; below 0, left."],
	["up", "Up (px)", -4096.0, 4096.0, 1.0, "Moves it up; below 0, down."],
	["nearer", "Nearer (m)", -60.0, 60.0, 0.05, "Moves it toward the camera; below 0, away."],
	["turn", "Turn (°)", -360.0, 360.0, 1.0, "Turns it round."],
	["lean", "Lean (°)", -180.0, 180.0, 1.0, "Leans it to the right; below 0, to the left."],
	["scale", "Size (times)", 0.05, 20.0, 0.05, "How big it is: 1 as it was made."],
]

var _biomes: MDS25DBiomePanel
var _preview: MDS25DPreview
## The piece picked (its name; "": none).
var chosen := ""
var _fill := false
var _bake: Button
var _unbake: Button
var _state: Label
var _list: OptionButton
var _tools: VBoxContainer
var _numbers := {}
var _hide: CheckBox
var _lock: CheckBox
var _swap: OptionButton
var _reset: Button

func _init(biomes: MDS25DBiomePanel = null, preview: MDS25DPreview = null) -> void:
	_biomes = biomes
	_preview = preview
	var row := HFlowContainer.new()
	add_child(row)
	_bake = _button(row, "Bake", "Saves this room's 3D to a file that the game loads instead of building it. Bake again after changing the room or its biome.", bake)
	_unbake = _button(row, "Unbake", "Builds this room from its 2D again. The baked file stays.", unbake)
	_state = MDS25DBiomePanel._note()
	add_child(_state)
	_list = OptionButton.new()
	_list.tooltip_text = "Click a piece in the picture to change it. The pieces changed by hand are listed here."
	_list.clip_text = true
	_list.item_selected.connect(func(i: int) -> void: pick(str(_list.get_item_metadata(i))))
	add_child(_list)
	_tools = VBoxContainer.new()
	add_child(_tools)
	var grid := GridContainer.new()
	grid.columns = 2
	_tools.add_child(grid)
	for n: Array in NUMBERS:
		var l := Label.new()
		l.text = n[1]
		grid.add_child(l)
		var s := SpinBox.new()
		s.min_value = n[2]
		s.max_value = n[3]
		s.step = n[4]
		s.tooltip_text = n[5]
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.value_changed.connect(func(v: float) -> void: set_value(n[0], v))
		grid.add_child(s)
		_numbers[n[0]] = s
	var l := Label.new()
	l.text = "Show"
	grid.add_child(l)
	_swap = OptionButton.new()
	_swap.tooltip_text = "Puts another thing in this piece's place."
	_swap.clip_text = true
	_swap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_swap.item_selected.connect(_on_swap)
	grid.add_child(_swap)
	var ticks := HFlowContainer.new()
	_tools.add_child(ticks)
	_hide = _tick(ticks, "Hide", "Not shown.", "hidden")
	_lock = _tick(ticks, "Lock", "Stays as it is whatever Shuffle and the biome's settings do.", "locked")
	_reset = _button(ticks, "Reset piece", "Puts this piece back as it was made.", reset)

func _button(at: Control, text: String, tip: String, does: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(does)
	at.add_child(b)
	return b

func _tick(at: Control, text: String, tip: String, key: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.tooltip_text = tip
	c.toggled.connect(func(on: bool) -> void: set_value(key, on))
	at.add_child(c)
	return c

# --- What is shown ------------------------------------------------------------------------------------

func _world() -> MDSWorld:
	return _biomes._world()

func _edits() -> MDS25DRoomEdits:
	return MDS25DView.edits_in(_world(), _biomes._room) if _world() else null

## The piece picked as it is built now ({}: none, or it isn't made any more).
func piece() -> Dictionary:
	for p: Dictionary in _preview.pieces:
		if not chosen.is_empty() and (p.id == chosen or (p.edit and (p.edit as MDS25DPieceEdit).id == chosen)):
			return p
	return {}

## Its change by hand, or null.
func edit() -> MDS25DPieceEdit:
	var edits := _edits()
	return edits.find(chosen) if edits else null

## Picks piece [param id] ("": none).
func pick(id: String) -> void:
	chosen = id
	refresh()
	_show.call_deferred()

## Scrolls the dock to the controls of the piece picked.
func _show() -> void:
	var up := get_parent()
	while up and not up is ScrollContainer:
		up = up.get_parent()
	if up and _tools.is_visible_in_tree():
		(up as ScrollContainer).ensure_control_visible(_reset)
		(up as ScrollContainer).ensure_control_visible(_list)

## Shows the room as it stands. The biome panel calls it.
func refresh() -> void:
	var world := _world()
	visible = world != null and not _biomes._room.is_empty() and _preview.room() != null
	if not visible:
		chosen = ""
		return
	var at := MDS25DRoomBake.status(world, _biomes._room, _preview.room())
	_unbake.disabled = not at.baked
	_bake.text = "Bake again" if at.baked else "Bake"
	_bake.disabled = at.baked and not at.old
	_state.text = "" if not at.baked else "Baked, but out of date: this room or its biome changed since." if at.old else "Baked: the game loads this room from %s." % (at.path as String).get_file()
	_state.visible = at.baked
	var edits := _edits()
	var why := {}
	for o: Dictionary in _preview.orphans:
		why[(o.edit as MDS25DPieceEdit).id] = o.why
	var p := piece()
	if p.is_empty() and not (edits and edits.find(chosen)):
		chosen = ""
	elif not p.is_empty() and p.edit:
		chosen = (p.edit as MDS25DPieceEdit).id
	_fill = true
	_list.clear()
	_add("Click a piece in the picture to change it", "")
	if not p.is_empty() and not p.edit:
		_add(MDS25DPieceEdit.title_of(p.what, p.label, p.place), chosen)
	for e in edits.edits if edits else []:
		if e:
			_add("%s%s" % [e.title(), " (lost: %s)" % why[e.id] if why.has(e.id) else " (hidden)" if e.hidden else " (locked)" if e.locked else ""], e.id)
	# A baked room shows its file, not its pieces.
	_list.visible = not _preview.shown_baked
	_tools.visible = not chosen.is_empty() and not _preview.shown_baked
	var e := edit()
	var made := e if e else MDS25DPieceEdit.new()
	for v: Array in [["right", made.move.x], ["up", -made.move.y], ["nearer", made.move_depth], ["turn", made.turn], ["lean", made.lean], ["scale", made.scale]]:
		(_numbers[v[0]] as SpinBox).set_value_no_signal(v[1])
	_hide.set_pressed_no_signal(made.hidden)
	_lock.set_pressed_no_signal(made.locked)
	_reset.disabled = e == null
	_swap.clear()
	_swap.add_item(_NONE)
	for k: String in MDS25DShapes.PROPS:
		_swap.add_item(k.capitalize())
		if made.swap == "prop:" + k:
			_swap.select(_swap.item_count - 1)
	if not made.swap.is_empty() and not made.swap.begins_with("prop:"):
		_swap.add_item(made.swap.get_file())
		_swap.select(_swap.item_count - 1)
	_swap.add_item(_SCENE)
	_fill = false
	_preview.mark_piece(piece())

func _add(text: String, id: String) -> void:
	_list.add_item(text)
	_list.set_item_metadata(_list.item_count - 1, id)
	if id == chosen:
		_list.select(_list.item_count - 1)

## What to know of the changes that found no piece, a line each.
func notes() -> PackedStringArray:
	var out := PackedStringArray()
	for o: Dictionary in _preview.orphans:
		out.append("Your change to the %s is kept but not used: %s. Pick it in the list to reset it." % [(o.edit as MDS25DPieceEdit).title(), o.why])
	return out

# --- What is changed ----------------------------------------------------------------------------------

func _on_swap(i: int) -> void:
	var text := _swap.get_item_text(i)
	if text == _SCENE:
		var d := FileDialog.new()
		d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		d.access = FileDialog.ACCESS_RESOURCES
		d.filters = PackedStringArray(["*.tscn, *.scn, *.glb, *.gltf ; 3D scenes"])
		d.file_selected.connect(func(path: String) -> void: set_value("swap", path))
		d.visibility_changed.connect(func() -> void:
			if not d.visible:
				d.queue_free()
				refresh())
		add_child(d)
		d.popup_centered_ratio(0.5)
	elif i == 0:
		set_value("swap", "")
	elif i <= MDS25DShapes.PROPS.size():
		set_value("swap", "prop:" + str(MDS25DShapes.PROPS[i - 1]))

## Changes [param key] of the piece picked: right, up (px), nearer (m), turn, lean (degrees), scale, hidden,
## locked or swap.
func set_value(key: String, v: Variant) -> void:
	if _fill or chosen.is_empty() or _preview.shown_baked:
		return
	var world := _biomes._fresh_world()
	if not world:
		return
	var id := _biomes._room
	var had := MDS25DView.edits_in(world, id)
	var edits := had.copy() if had else MDS25DRoomEdits.new()
	var p := piece()
	var e := edits.find(chosen)
	if not e:
		if p.is_empty():
			return
		e = edits.edit_for(p)
	match key:
		"right":
			e.move.x = v
		"up":
			e.move.y = -v
		"nearer":
			e.move_depth = v
		"locked":
			if v and not MDS25DRoomFiles.lock(world, id, _preview.room() as Node2D, e, edits):
				_biomes._say("This piece isn't made any more, so it can't be locked.")
				refresh()
				return
			if not v:
				e.locked = false
				e.kept = null
				e.kept_key = ""
		_:
			e.set(key, v)
	if e.is_plain():
		edits.edits.erase(e)
	_give("2.5D: %s of a piece" % key, world, edits)

## Puts the piece picked back as it was made.
func reset() -> void:
	var world := _biomes._fresh_world()
	var had := MDS25DView.edits_in(world, _biomes._room) if world else null
	if not had or not had.find(chosen):
		return
	var edits := had.copy()
	var e := edits.find(chosen)
	edits.edits.erase(e)
	if _give("2.5D: reset piece", world, edits):
		_biomes._say("%s is as it was made." % e.title())

func _give(title: String, world: MDSWorld, edits: MDS25DRoomEdits) -> bool:
	world.checkpoint()
	var step := MDS25DRoomFiles.give_edits(world, _biomes._room, edits)
	if step.is_empty():
		world.discard_since_checkpoint()
		_biomes._say("The changes could not be saved.")
		return false
	_biomes._say("")
	_biomes._commit(title, step, world)
	return true

## Bakes the room shown.
func bake() -> void:
	var world := _biomes._fresh_world()
	if not world:
		return
	var id := _biomes._room
	var why := MDS25DRoomBake.refusal(world, id, _preview.room())
	if not why.is_empty():
		_biomes._say(why)
		return
	world.checkpoint()
	var step := MDS25DRoomFiles.bake(world, id, _preview.room() as Node2D)
	if step.is_empty():
		world.discard_since_checkpoint()
		_biomes._say("The bake could not be saved.")
		return
	_biomes._commit("2.5D: bake %s" % id, step, world)
	_biomes._say("%s is baked. To change it, Unbake it (or untick Room's 3D scene to see it live), then bake again." % id)

## Shows the room as it is built again.
func unbake() -> void:
	var world := _biomes._fresh_world()
	if not world:
		return
	world.checkpoint()
	var step := MDS25DRoomFiles.unbake(world, _biomes._room)
	if step.is_empty():
		world.discard_since_checkpoint()
		return
	_biomes._commit("2.5D: unbake %s" % _biomes._room, step, world)
	_biomes._say("%s is built from its 2D again. The baked file stays." % _biomes._room)
