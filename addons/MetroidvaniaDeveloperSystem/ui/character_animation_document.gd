@tool
class_name MDSCharacterAnimationDocument
extends RefCounted
## The animations of one character, with every edit the Character animations dialog makes: no UI, so
## it can be tested and driven by itself. Each edit is one undo step in [member undo].

signal changed

## The player's attacks, when its scene names none.
const ATTACKS: Array[StringName] = [&"attack_slash_1", &"attack_slash_2", &"attack_slash_3", &"attack_air_1", &"attack_air_2", &"attack_up", &"attack_down", &"attack_charge"]
const COMBOS: Array[StringName] = [&"ground_combo", &"air_combo"]
const SINGLES: Array[StringName] = [&"up_attack", &"down_attack", &"charge_attack"]

## An [MDSPlayer] or an [MDSEnemy].
var target: Node
## An UndoRedo, or the editor's EditorUndoRedoManager.
var undo: Object:
	set(v):
		undo = v
		fight.undo = v
## Its fight, when it has moves.
var fight := MDSFightDocument.new()

func _init() -> void:
	undo = UndoRedo.new()
	fight.changed.connect(func() -> void: changed.emit())
	fight.values_changed.connect(func() -> void: changed.emit())

## Whether [param obj] is a character with animations. A player's script doesn't run in the editor,
## so it is told by its script alone.
static func handles(obj: Object) -> bool:
	return is_player(obj) or obj is MDSEnemy

static func is_player(obj: Object) -> bool:
	var s := obj.get_script() as Script if is_instance_valid(obj) else null
	while s:
		if s == MDSPlayer:
			return true
		s = s.get_base_script()
	return false

func open(node: Node) -> void:
	target = node
	fight.open(node if node is MDSMoveBoss or node is MDSMoveEnemy else null)
	changed.emit()

func is_open() -> bool:
	return is_instance_valid(target)

func animations() -> MDSCharacterAnimations:
	return target.get(&"animations") as MDSCharacterAnimations if is_open() else null

func body_size() -> Vector2:
	return target.get(&"body_size") if is_open() else Vector2(32, 32)

# --- What it can show -----------------------------------------------------------------------------

## Everything it can show, each [code]{key, group}[/code]: its states, kinds of moves, attacks, and
## the names its moves and clips give.
func rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_open():
		return out
	var seen := {}
	var add := func(key: StringName, group: String) -> void:
		if key != &"" and not seen.has(key):
			seen[key] = true
			out.append({"key": key, "group": group})
	for k in _state_keys():
		add.call(k, "State")
	if is_player(target):
		for k in _attack_keys():
			add.call(k, "Attack")
	elif target is MDSMoveBoss or target is MDSMoveEnemy:
		for k in MDSAnimationKeys.MOVES:
			add.call(k, "Move")
		for e in move_rows():
			add.call((e["move"] as MDSMove).animation, "Named")
		if target is MDSMoveBoss:
			for p in fight.phases():
				if p:
					add.call(p.enter_animation, "Named")
	var a := animations()
	if a:
		for c in a.clips:
			if c:
				add.call(c.key, "Named")
	return out

func _state_keys() -> Array[StringName]:
	var out: Array[StringName] = []
	if is_player(target):
		for n in MDSPlayer.STATE_NAMES:
			out.append(MDSAnimationKeys.of_state(n))
		var machine := target.get_node_or_null(^"StateMachine")
		if machine:
			for s in machine.get_children():
				var own: Variant = s.get(&"animation")
				out.append(StringName(str(own)) if own and not str(own).is_empty() else MDSAnimationKeys.of_state(s.name))
		out.erase(&"attack")
		return out
	out.append(&"idle")
	if target is MDSMoveEnemy or target is MDSMoveBoss:
		out.append(&"walk")
	# Made by one of its kind that is thrown away: making them changes it.
	var script := target.get_script() as Script
	while script and not script.is_tool():
		script = script.get_base_script()
	var one: Object = script.new() if script else null
	if one is MDSEnemy:
		for s: Node in (one as MDSEnemy)._make_states():
			if not s is MDSMoveState:
				out.append(MDSAnimationKeys.of_state(s.name))
			s.free()
		(one as MDSEnemy).free()
	var machine := target.get_node_or_null(^"StateMachine")
	if machine:
		for s in machine.get_children():
			if not s is MDSMoveState:
				out.append(MDSAnimationKeys.of_state(s.name))
	out.append_array([&"hurt", &"dead"] as Array[StringName])
	if target is MDSMoveBoss:
		out.append(&"phase_change")
	return out

func _attack_keys() -> Array[StringName]:
	var out: Array[StringName] = [&"attack"]
	var found: Array[StringName] = []
	var c := target.get_node_or_null(^"Attacks")
	if c:
		for list in COMBOS:
			for a: Variant in (c.get(list) if c.get(list) is Array else []):
				if a is MDSAttackData:
					found.append(MDSAnimationKeys.of_attack(a))
		for n in SINGLES:
			if c.get(n) is MDSAttackData:
				found.append(MDSAnimationKeys.of_attack(c.get(n)))
	out.append_array(found)
	out.append_array(ATTACKS)
	out.append_array(MDSAnimationKeys.PLAYER_EXTRAS)
	return out

## The moves of its fight that show something, each [code]{move, phase}[/code].
func move_rows() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not fight.is_open():
		return out
	var roots: Array = fight.phases() if fight.has_phases() else [fight.root()]
	var seen := {}
	for i in roots.size():
		for e in MDSMoveTree.walk(roots[i]):
			var move := e["res"] as MDSMove
			if move and not seen.has(move) and (move.animation_key() != &"" or move is MDSMoveCue):
				seen[move] = true
				out.append({"move": move, "phase": i})
	return out

func moves_editable() -> bool:
	return fight.is_open() and not fight.read_only

## What shows for [param key], in words.
func status(key: StringName) -> String:
	var a := animations()
	if not a or not a.is_usable():
		return "Built-in"
	if a.has_key(key):
		return "%d frames" % a.get_frames().get_frame_count(key)
	var shown := a.resolve(key, not key in MDSAnimationKeys.EXACT)
	return "→ %s" % shown if shown != &"" else "—"

# --- Edits ----------------------------------------------------------------------------------------

## Applies [param edits], each [code][object, property, value][/code], as one undo step.
func commit(label: String, edits: Array) -> bool:
	if not is_open() or edits.is_empty():
		return false
	var before: Array = edits.map(func(e: Array) -> Array: return [e[0], e[1], e[0].get(e[1])])
	# By methods of this document, not properties: the editor keeps the undo of a scene and of a file
	# apart, and one step here can change both.
	if undo is UndoRedo:
		(undo as UndoRedo).create_action(label)
		(undo as UndoRedo).add_do_method(_apply.bind(edits))
		(undo as UndoRedo).add_undo_method(_apply.bind(before))
	else:
		undo.call(&"create_action", label, 0, target)
		undo.call(&"add_do_method", self, &"_apply", edits)
		undo.call(&"add_undo_method", self, &"_apply", before)
	undo.call(&"commit_action")
	return true

func _apply(edits: Array) -> void:
	for e: Array in edits:
		if is_instance_valid(e[0]):
			(e[0] as Object).set(e[1], e[2])
	var a := animations()
	if a and is_own_file():
		ResourceSaver.save(a)
	if is_open():
		target.notify_property_list_changed()
	changed.emit()

## Whether its animations are a file of their own, rather than part of its scene.
func is_own_file() -> bool:
	var a := animations()
	return a != null and not a.resource_path.is_empty() and not a.resource_path.contains("::")

## Gives it animations when it has none.
func ensure() -> bool:
	if animations():
		return true
	return commit("Add animations", [[target, &"animations", MDSCharacterAnimations.new()]])

## Back to the built-in look.
func clear() -> bool:
	return animations() != null and commit("Clear animations", [[target, &"animations", null]])

func use(a: MDSCharacterAnimations) -> bool:
	return a != null and commit("Set animations", [[target, &"animations", a]])

func set_value(prop: StringName, value: Variant) -> bool:
	return animations() != null and animations().get(prop) != value and commit("Set %s" % prop, [[animations(), prop, value]])

func add_sheet(texture: Texture2D, cell: Vector2i) -> MDSSpriteSheet:
	if not texture or not ensure():
		return null
	var s := MDSSpriteSheet.make(texture, cell)
	var list := animations().sheets.duplicate()
	list.append(s)
	return s if commit("Add a spritesheet", [[animations(), &"sheets", list]]) else null

## Takes out [param sheet] and the clips made from it.
func remove_sheet(sheet: MDSSpriteSheet) -> bool:
	var a := animations()
	if not a or not sheet in a.sheets:
		return false
	var list := a.sheets.duplicate()
	list.erase(sheet)
	var kept: Array[MDSAnimationClip] = []
	for c in a.clips:
		if c and c.sheet != sheet:
			kept.append(c)
	return commit("Remove a spritesheet", [[a, &"sheets", list], [a, &"clips", kept]])

func set_sheet_value(sheet: MDSSpriteSheet, prop: StringName, value: Variant) -> bool:
	return sheet != null and sheet.get(prop) != value and commit("Set %s" % prop, [[sheet, prop, value]])

func _clip_edits(clips: Array[MDSAnimationClip], key: StringName, sheet: MDSSpriteSheet, frames: PackedInt32Array) -> Array:
	var old := animations().get_clip(key)
	if old:
		return [[old, &"sheet", sheet], [old, &"frames", frames], [old, &"animation", &""]]
	clips.append(MDSAnimationClip.make(key, sheet, frames, 12.0, not MDSAnimationKeys.is_one_shot(key)))
	return []

## The frames of [param key] are [param frames] of [param sheet].
func set_frames(key: StringName, sheet: MDSSpriteSheet, frames: PackedInt32Array) -> bool:
	return _set_many({key: frames}, {key: sheet}, "Set the frames of %s" % key)

func _set_many(frames: Dictionary, sheets: Dictionary, label: String) -> bool:
	if frames.is_empty() or not ensure():
		return false
	var clips := animations().clips.duplicate()
	var edits: Array = []
	for key: StringName in frames:
		edits.append_array(_clip_edits(clips, key, sheets[key], frames[key]))
	if clips.size() != animations().clips.size():
		edits.append([animations(), &"clips", clips])
	return commit(label, edits)

## Uses animation [param animation] of [member MDSCharacterAnimations.frames] for [param key].
func set_from_frames(key: StringName, animation: StringName) -> bool:
	var a := animations()
	if not a:
		return false
	var old := a.get_clip(key)
	if old:
		return commit("Set %s" % key, [[old, &"animation", animation]])
	var c := MDSAnimationClip.make(key, null, PackedInt32Array(), 12.0, not MDSAnimationKeys.is_one_shot(key))
	c.animation = animation
	var clips := a.clips.duplicate()
	clips.append(c)
	return commit("Set %s" % key, [[a, &"clips", clips]])

func set_clip_value(key: StringName, prop: StringName, value: Variant) -> bool:
	var c := animations().get_clip(key) if animations() else null
	return c != null and c.get(prop) != value and commit("Set %s" % prop, [[c, prop, value]])

func clear_clip(key: StringName) -> bool:
	var a := animations()
	if not a or not a.get_clip(key):
		return false
	var kept: Array[MDSAnimationClip] = []
	for c in a.clips:
		if c and c.key != key:
			kept.append(c)
	return commit("Clear %s" % key, [[a, &"clips", kept]])

## Row [param first] of [param sheet] for the first of [param keys], the next for the next...
func fill_rows(sheet: MDSSpriteSheet, first: int, keys: Array[StringName]) -> bool:
	var frames := {}
	var sheets := {}
	for i in keys.size():
		var row := sheet.row_frames(first + i)
		if not row.is_empty():
			frames[keys[i]] = row
			sheets[keys[i]] = sheet
	return _set_many(frames, sheets, "Fill from a spritesheet")

## Sheets named like a state or move ("player_run.png") become its animation.
func match_names() -> int:
	var a := animations()
	if not a:
		return 0
	var keys: Array[StringName] = []
	for r in rows():
		keys.append(r["key"])
	var frames := {}
	var sheets := {}
	for s in a.sheets:
		var key := key_of_file(s.texture.resource_path, keys) if s and s.texture else &""
		if key != &"" and not a.has_key(key) and not frames.has(key):
			frames[key] = PackedInt32Array(range(s.frame_count()))
			sheets[key] = s
	if not frames.is_empty():
		_set_many(frames, sheets, "Match the spritesheets' names")
	return frames.size()

## Which of [param keys] the name of file [param path] says (empty: none).
static func key_of_file(path: String, keys: Array[StringName]) -> StringName:
	var words := "_%s_" % path.get_file().get_basename().to_snake_case().replace("-", "_").replace(" ", "_")
	var best := &""
	for k in keys:
		if words.contains("_%s_" % k) and String(k).length() > String(best).length():
			best = k
	return best

## Scales the art to be as tall as the body.
func fit_to_body() -> bool:
	var a := animations()
	if not a or not a.is_usable():
		return false
	var t := a.get_frames().get_frame_texture(a.resolve(&"idle"), 0)
	if not t or t.get_height() <= 0:
		return false
	return commit("Fit to body", [[a, &"scale", Vector2.ONE * body_size().y / t.get_height()], [a, &"offset", Vector2.ZERO]])

func set_move_animation(move: MDSMove, animation: StringName) -> bool:
	return moves_editable() and move.animation != animation and fight.set_value(move, &"animation", animation)

## Makes its animations a file of their own at [param path].
func save_as(path: String) -> bool:
	var a := animations()
	if not a or ResourceSaver.save(a, path) != OK:
		return false
	a.take_over_path(path)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().update_file(path)
		EditorInterface.mark_scene_as_unsaved()
	changed.emit()
	return true
