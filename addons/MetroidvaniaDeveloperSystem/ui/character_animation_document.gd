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

## An [MDSPlayer], an [MDSEnemy] or an [MDSAnimatedProp].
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
	return is_player(obj) or obj is MDSEnemy or obj is MDSAnimatedProp

## Whether it is an animated object of a room, not a character.
func is_prop() -> bool:
	return is_open() and target is MDSAnimatedProp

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
	if is_prop():
		# An object has no body: its box, as tall as its art (with none yet, a placeholder's).
		return (target as MDSAnimatedProp).get_rect().size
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
	if is_prop():
		# l10n: text
		add.call(MDSAnimatedProp.IDLE, "Loops (modes Always and Mixed)")
		add.call(MDSAnimatedProp.PASS, "Plays while the player, an enemy or a boss passes through it")
		var prop := target as MDSAnimatedProp
		add.call(prop.animation, "Loops (modes Always and Mixed)")
		add.call(prop.pass_animation, "Plays while the player, an enemy or a boss passes through it")
		var own := animations()
		if own:
			for c in own.clips:
				if c:
					add.call(c.key, "Named")
		return out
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
				# The others a state plays partway (climb_animation, ending_animation...).
				for p in s.get_property_list():
					var pname := str(p.name)
					if pname.ends_with("_animation") and p.type == TYPE_STRING_NAME:
						var k := StringName(str(s.get(pname)))
						if k != &"" and not k in out:
							out.append(k)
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
		return "—" if is_prop() else "Built-in"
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
	var edits: Array = [[a, &"sheets", list]]
	for c in a.clips:
		if not c:
			continue
		if c.is_custom():
			# Frames picked one by one lose those of the sheet; with none left, the clip goes.
			var left: Array[MDSAnimationFrame] = []
			for f in c.custom_frames:
				if f and f.sheet != sheet:
					left.append(f)
			if left.is_empty():
				continue
			if left.size() != c.custom_frames.size():
				edits.append([c, &"custom_frames", left])
			kept.append(c)
		elif c.sheet != sheet:
			kept.append(c)
	edits.append([a, &"clips", kept])
	return commit("Remove a spritesheet", edits)

func set_sheet_value(sheet: MDSSpriteSheet, prop: StringName, value: Variant) -> bool:
	return sheet != null and sheet.get(prop) != value and commit("Set %s" % prop, [[sheet, prop, value]])

func _clip_edits(clips: Array[MDSAnimationClip], key: StringName, sheet: MDSSpriteSheet, frames: PackedInt32Array) -> Array:
	var old := animations().get_clip(key)
	if old:
		var none: Array[MDSAnimationFrame] = []
		return [[old, &"sheet", sheet], [old, &"frames", frames], [old, &"animation", &""], [old, &"custom_frames", none]]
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

# --- Frames one by one ----------------------------------------------------------------------------

## The frames of [param key], one by one (new ones when its frames are a sheet's cells).
func frames_of(key: StringName) -> Array[MDSAnimationFrame]:
	var c := animations().get_clip(key) if animations() else null
	return c.frame_list() if c else ([] as Array[MDSAnimationFrame])

## The frames of [param key] are [param list], picked one by one.
func set_custom_frames(key: StringName, list: Array[MDSAnimationFrame], label := "") -> bool:
	if key == &"" or not ensure():
		return false
	var text := label if not label.is_empty() else "Set the frames of %s" % key
	var a := animations()
	var old := a.get_clip(key)
	if old:
		return commit(text, [[old, &"custom_frames", list], [old, &"animation", &""]])
	var c := MDSAnimationClip.make(key, null, PackedInt32Array(), 12.0, not MDSAnimationKeys.is_one_shot(key))
	c.custom_frames = list
	var clips := a.clips.duplicate()
	clips.append(c)
	return commit(text, [[a, &"clips", clips]])

## Adds cells [param indices] of [param sheet] after the frames of [param key] (with [param at]:
## before frame [param at]). Frames of several sheets can make one animation this way.
func add_sheet_frames(key: StringName, sheet: MDSSpriteSheet, indices: PackedInt32Array, at := -1) -> bool:
	var add: Array[MDSAnimationFrame] = []
	for i in indices:
		if sheet and sheet.has_frame(i):
			add.append(MDSAnimationFrame.of_sheet(sheet, i))
	return _insert(key, add, at, "Add frames to %s" % key)

## Adds pictures [param textures], each a frame, after the frames of [param key].
func add_image_frames(key: StringName, textures: Array[Texture2D], at := -1) -> bool:
	var add: Array[MDSAnimationFrame] = []
	for t in textures:
		if t:
			add.append(MDSAnimationFrame.of_texture(t))
	return _insert(key, add, at, "Add pictures to %s" % key)

func _insert(key: StringName, add: Array[MDSAnimationFrame], at: int, label: String) -> bool:
	if add.is_empty():
		return false
	var list := frames_of(key)
	var i := list.size() if at < 0 or at > list.size() else at
	for f in add:
		list.insert(i, f)
		i += 1
	return set_custom_frames(key, list, label)

## Moves frame [param index] of [param key] [param by] places (-1: one earlier).
func move_frame(key: StringName, index: int, by: int) -> bool:
	var list := frames_of(key)
	var to := index + by
	if by == 0 or index < 0 or index >= list.size() or to < 0 or to >= list.size():
		return false
	var f := list[index]
	list.remove_at(index)
	list.insert(to, f)
	return set_custom_frames(key, list, "Move a frame")

## Shows frame [param index] twice.
func duplicate_frame(key: StringName, index: int) -> bool:
	var list := frames_of(key)
	if index < 0 or index >= list.size():
		return false
	list.insert(index + 1, list[index].duplicate() as MDSAnimationFrame)
	return set_custom_frames(key, list, "Duplicate a frame")

func remove_frame(key: StringName, index: int) -> bool:
	var list := frames_of(key)
	if index < 0 or index >= list.size():
		return false
	list.remove_at(index)
	return set_custom_frames(key, list, "Remove a frame")

## The frames of [param key] the other way round.
func reverse_frames(key: StringName) -> bool:
	var list := frames_of(key)
	if list.size() < 2:
		return false
	list.reverse()
	return set_custom_frames(key, list, "Reverse the frames")

## Sets [param prop] ([code]duration[/code], [code]offset[/code]...) of frame [param index] of
## [param key]. Frames that were a sheet's cells are picked one by one from then on.
func set_frame_value(key: StringName, index: int, prop: StringName, value: Variant) -> bool:
	var c := animations().get_clip(key) if animations() else null
	if not c:
		return false
	var list := c.frame_list()
	if index < 0 or index >= list.size() or list[index].get(prop) == value:
		return false
	if c.is_custom():
		return commit("Set %s" % prop, [[list[index], prop, value]])
	list[index].set(prop, value)
	return set_custom_frames(key, list, "Set %s" % prop)

## Sets [param prop] of every frame of [param key] to [param value] (one length for all, say).
func set_all_frames(key: StringName, prop: StringName, value: Variant) -> bool:
	var c := animations().get_clip(key) if animations() else null
	if not c:
		return false
	if not c.is_custom():
		var list := c.frame_list()
		for f in list:
			f.set(prop, value)
		return not list.is_empty() and set_custom_frames(key, list, "Set %s" % prop)
	var edits: Array = []
	for f in c.custom_frames:
		if f and f.get(prop) != value:
			edits.append([f, prop, value])
	return commit("Set %s" % prop, edits)

## The frames of [param key] become its sheet's cells again, when they are all cells of one sheet
## and none has a length or offset of its own.
func simplify_frames(key: StringName) -> bool:
	var c := animations().get_clip(key) if animations() else null
	if not c or not c.is_custom() or not c.custom_frames[0]:
		return false
	var sheet: MDSSpriteSheet = c.custom_frames[0].sheet
	var cells := PackedInt32Array()
	for f in c.custom_frames:
		if not f or sheet == null or f.sheet != sheet or not is_equal_approx(f.duration, 1.0) or f.offset != Vector2i.ZERO:
			return false
		cells.append(f.index)
	var none: Array[MDSAnimationFrame] = []
	return commit("Simplify %s" % key, [[c, &"custom_frames", none], [c, &"sheet", sheet], [c, &"frames", cells]])

# --- Importing ------------------------------------------------------------------------------------

## The keys of [method rows].
func row_keys() -> Array[StringName]:
	var keys: Array[StringName] = []
	for r in rows():
		keys.append(r["key"])
	return keys

## Pictures of single frames ([code]run_01.png, run_02.png, jump_1.png[/code]): those named alike
## make one animation, in the order of their numbers, for the state or move their name says. Those
## whose name says none go to [param fallback_key] when they are the only group. Returns how many
## animations were made.
func import_sequence(paths: PackedStringArray, fallback_key: StringName) -> int:
	var groups := group_sequence(paths)
	var keys := row_keys()
	var frames := {}
	for name: String in groups:
		var key := key_of_file(name + ".png", keys)
		if key == &"":
			key = fallback_key if groups.size() == 1 or name.is_empty() else StringName(name)
		if key == &"":
			continue
		var list: Array[MDSAnimationFrame] = []
		list.assign(frames.get(key, []))
		for p: String in groups[name]:
			var t := MDSAsepriteImport.load_texture(p)
			if t:
				list.append(MDSAnimationFrame.of_texture(t))
		if not list.is_empty():
			frames[key] = list
	if frames.is_empty() or not ensure():
		return 0
	var a := animations()
	var clips := a.clips.duplicate()
	var edits: Array = []
	for key: StringName in frames:
		var old := a.get_clip(key)
		if old:
			edits.append_array([[old, &"custom_frames", frames[key]], [old, &"animation", &""]])
		else:
			var c := MDSAnimationClip.make(key, null, PackedInt32Array(), 12.0, not MDSAnimationKeys.is_one_shot(key))
			c.custom_frames = frames[key]
			clips.append(c)
	if clips.size() != a.clips.size():
		edits.append([a, &"clips", clips])
	commit("Import pictures", edits)
	return frames.size()

## [param paths] by the name they share once their number is taken off, each in number order.
static func group_sequence(paths: PackedStringArray) -> Dictionary:
	var number := RegEx.create_from_string("^(.*?)[ _.\\-]*(\\d+)$")
	var groups := {}
	var order := {}
	for p in paths:
		var base := p.get_file().get_basename()
		var m := number.search(base)
		var name := (m.get_string(1) if m else base).to_snake_case()
		if not groups.has(name):
			groups[name] = []
		groups[name].append(p)
		order[p] = int(m.get_string(2)) if m else 0
	for name: String in groups:
		(groups[name] as Array).sort_custom(func(x: String, y: String) -> bool:
			return order[x] < order[y] if order[x] != order[y] else x.naturalnocasecmp_to(y) < 0)
	return groups

## Imports Aseprite export [param json] (its .json, the picture beside it): each tag becomes the
## animation of the state or move its name says, frame lengths and direction kept. Without tags it
## all goes to [param untagged]. Returns [code]{clips, keys}[/code], or [code]{error}[/code].
func import_aseprite(json: String, untagged := &"idle") -> Dictionary:
	var data := MDSAsepriteImport.read(json)
	if data.has("error"):
		return data
	var texture := MDSAsepriteImport.load_texture(data["image"])
	if not texture:
		return {"error": "The picture of %s (%s) could not be read." % [json.get_file(), str(data["image"]).get_file()]}
	var made := MDSAsepriteImport.make_clips(data, texture, row_keys(), untagged, json)
	var made_clips: Array[MDSAnimationClip] = []
	made_clips.assign(made["clips"])
	if made_clips.is_empty() or not ensure():
		return {"error": "%s has no frames." % json.get_file()}
	var a := animations()
	var keys: Array[StringName] = []
	for c in made_clips:
		keys.append(c.key)
	var clips: Array[MDSAnimationClip] = []
	for c in a.clips:
		if c and not c.key in keys:
			clips.append(c)
	clips.append_array(made_clips)
	var edits: Array = [[a, &"clips", clips]]
	var sheet: MDSSpriteSheet = made["sheet"]
	if sheet:
		# The sheet of the animations it replaces makes way, unless others use it; so does a sheet of
		# the same picture.
		var kept := _sheets_of(clips)
		var replaced := _sheets_of(a.clips.filter(func(c: MDSAnimationClip) -> bool: return c and c.key in keys))
		var sheets: Array[MDSSpriteSheet] = []
		for s in a.sheets:
			var same_picture := s and s.texture and not texture.resource_path.is_empty() and s.texture.resource_path == texture.resource_path
			if s and (kept.has(s) or not (replaced.has(s) or same_picture)):
				sheets.append(s)
		sheets.append(sheet)
		edits.append([a, &"sheets", sheets])
	if not json in a.aseprite_files:
		var files := a.aseprite_files.duplicate()
		files.append(json)
		edits.append([a, &"aseprite_files", files])
	commit("Import %s" % json.get_file(), edits)
	return {"clips": made_clips.size(), "keys": keys}

## The sheets [param clips] take frames from.
static func _sheets_of(clips: Array) -> Dictionary:
	var out := {}
	for c: MDSAnimationClip in clips:
		if not c:
			continue
		if c.sheet:
			out[c.sheet] = true
		for f in c.custom_frames:
			if f and f.sheet:
				out[f.sheet] = true
	return out

## Imports every Aseprite export it came from again, after the art changed. Returns how many
## animations were made, or -1 when a file is gone.
func reimport_aseprite() -> int:
	var a := animations()
	if not a:
		return 0
	var total := 0
	for json in a.aseprite_files.duplicate():
		var r := import_aseprite(json)
		if r.has("error"):
			return -1
		total += int(r["clips"])
	return total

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
