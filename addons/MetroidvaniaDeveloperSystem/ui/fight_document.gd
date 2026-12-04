@tool
class_name MDSFightDocument
extends RefCounted
## The fight open in the Fight editor, with every edit it can make: no UI, so it can be tested and
## driven by itself. It edits the resources themselves, so a fight stays editable by hand, in code or
## in the graph. Each edit is one undo step in [member undo].

signal changed
## An edit changed values only, not the shape of the fight (no need to rebuild what is being typed in).
signal values_changed

## The properties of a boss a recipe sets.
const RECIPE_PROPS: Array[StringName] = [&"uses_gravity", &"look", &"body_size", &"body_color", &"stagger_hits", &"stagger_time", &"falls_when_staggered", &"damage_type", &"on_death", &"phases"]
## The properties of an enemy a combat style sets.
const STYLE_ENEMY_PROPS: Array[StringName] = [&"uses_gravity", &"look", &"body_size", &"body_color", &"damage_type", &"fight_fx", &"moves"]
const BOSS_FIELDS: Array[StringName] = [&"boss_name", &"stagger_hits", &"stagger_time", &"phase_pause", &"falls_when_staggered", &"rest_time", &"wake_range"]
const ENEMY_FIELDS: Array[StringName] = [&"wait_to_see", &"uses_gravity"]

## An [MDSMoveBoss], an [MDSMoveEnemy], or a phase or move from a .tres file.
var target: Object
## An UndoRedo, or the editor's EditorUndoRedoManager.
var undo: Object
var phase_index := 0
## A fight you can look at but not change, until [method make_editable]: a recipe, or built in code.
var read_only := false
## Why it is read-only.
var read_only_reason := ""

var _preview: Array[MDSBossPhase] = []
## An enemy's combat style, shown on a stand-in that is never in the scene.
var _preview_enemy: MDSMoveEnemy
var _entries: Array[Dictionary] = []

func _init() -> void:
	undo = UndoRedo.new()

func _notification(what: int) -> void:
	# A RefCounted going away can't call its own methods: free the stand-in here.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_preview_enemy):
		_preview_enemy.free()

func _drop_preview_enemy() -> void:
	if is_instance_valid(_preview_enemy):
		_preview_enemy.free()
	_preview_enemy = null

## Opens [param new_target] (null: nothing).
func open(new_target: Object) -> void:
	target = new_target
	phase_index = 0
	_reload()
	changed.emit()

func is_open() -> bool:
	return is_instance_valid(target)

func _reload() -> void:
	read_only = false
	read_only_reason = ""
	_preview.clear()
	_drop_preview_enemy()
	if not is_open():
		_entries = []
		return
	if target is MDSMoveBoss:
		var boss := target as MDSMoveBoss
		if boss.phases.is_empty():
			if not boss.recipe.is_empty():
				_preview = _recipe_phases(boss.recipe)
				read_only_reason = "This is the recipe \"%s\". Make it editable to change it." % boss.recipe
			elif MDSCombatStyles.has(boss.style):
				_preview = MDSCombatStyles.boss_phases(boss.style)
				read_only_reason = "This is the combat style \"%s\". Make it editable to change it." % boss.style
			elif _is_inherited(boss, MDSMoveBoss):
				if (boss.get_script() as Script).is_tool():
					_preview = boss._make_phases()
					read_only_reason = "These phases are built in code by %s. Make them editable to keep a copy in this scene." % _script_name(boss)
				else:
					read_only_reason = "%s builds its phases in code. Add @tool to its script to see them here." % _script_name(boss)
			read_only = not read_only_reason.is_empty()
	elif target is MDSMoveEnemy:
		var enemy := target as MDSMoveEnemy
		if not enemy.moves and MDSCombatStyles.has(enemy.style):
			_preview_enemy = MDSMoveEnemy.new()
			_preview_enemy.moves = MDSCombatStyles.enemy_moves(enemy.style)
			read_only = true
			read_only_reason = "This is the combat style \"%s\". Make it editable to change it." % enemy.style
		elif not enemy.moves and _is_inherited(enemy, MDSMoveEnemy) and not (enemy.get_script() as Script).is_tool():
			read_only = true
			read_only_reason = "%s builds its moves in code. Add @tool to its script to see them here." % _script_name(enemy)
	phase_index = clampi(phase_index, 0, maxi(0, phases().size() - 1))
	_entries = MDSMoveTree.walk(root())

func _is_inherited(node: Object, base: Script) -> bool:
	return node.get_script() != base

func _script_name(node: Object) -> String:
	return (node.get_script() as Script).resource_path.get_file()

## Phases of [param recipe], built on a boss that is never shown.
func _recipe_phases(recipe: String) -> Array[MDSBossPhase]:
	var tmp := MDSMoveBoss.new()
	MDSMoveRecipes.setup(tmp, recipe)
	var out := tmp.phases
	tmp.free()
	return out

## The phases it has (a boss only).
func phases() -> Array[MDSBossPhase]:
	if has_phases():
		return _preview if read_only else (target as MDSMoveBoss).phases
	return []

func has_phases() -> bool:
	return is_instance_valid(target) and target is MDSMoveBoss

## What the graph shows: this phase, the enemy, or the file's phase or move.
func root() -> Object:
	if not is_open():
		return null
	if has_phases():
		var list := phases()
		return list[phase_index] if phase_index < list.size() else null
	if read_only and is_instance_valid(_preview_enemy):
		return _preview_enemy
	return target

func entries() -> Array[Dictionary]:
	return _entries

## The entry at [param path] (empty: none).
func entry(path: String) -> Dictionary:
	for e in _entries:
		if e["path"] == path:
			return e
	return {}

func set_phase(index: int) -> void:
	phase_index = clampi(index, 0, maxi(0, phases().size() - 1))
	_entries = MDSMoveTree.walk(root())
	changed.emit()

## How many places in this fight use the same [param res].
func uses_of(res: Object) -> int:
	var n := 0
	for e in _entries:
		if e["res"] == res:
			n += 1
	return n

# --- Edits ---------------------------------------------------------------------------------------

## Applies [param edits], each [code][object, property, value][/code], as one undo step.
func commit(label: String, edits: Array, reshapes := true) -> bool:
	if read_only or not is_open() or edits.is_empty():
		return false
	var touched: Array = []
	if undo is UndoRedo:
		(undo as UndoRedo).create_action(label)
	else:
		var context: Object = target if target is Node else null
		undo.call(&"create_action", label, 0, context)
	for e: Array in edits:
		undo.call(&"add_do_property", e[0], e[1], e[2])
		undo.call(&"add_undo_property", e[0], e[1], e[0].get(e[1]))
		if not e[0] in touched:
			touched.append(e[0])
	# Undoing a change of values still rebuilds the fields: they show the old value again.
	if undo is UndoRedo:
		(undo as UndoRedo).add_do_method(_after.bind(touched, reshapes))
		(undo as UndoRedo).add_undo_method(_after.bind(touched, true))
	else:
		undo.call(&"add_do_method", self, &"_after", touched, reshapes)
		undo.call(&"add_undo_method", self, &"_after", touched, true)
	undo.call(&"commit_action")
	return true

func _after(touched: Array, reshapes: bool) -> void:
	_persist(touched)
	_reload()
	if reshapes:
		changed.emit()
	else:
		values_changed.emit()

## What lives in a .tres of its own is saved right away. What belongs to a scene is saved with it.
func _persist(touched: Array) -> void:
	var files := {}
	for o: Object in touched:
		if o is Resource:
			for file in _files_of(o as Resource):
				if file.ends_with(".tres") or file.ends_with(".res"):
					files[file] = true
	for file: String in files:
		var res := ResourceLoader.load(file)
		if res:
			ResourceSaver.save(res, file)

## The files [param res] is saved in: its own, or, for a look made in the editor (no file yet), those
## of the moves that wear it.
func _files_of(res: Resource) -> PackedStringArray:
	var file := res.resource_path.get_slice("::", 0)
	if not file.is_empty() or not res is MDSMoveLook:
		return PackedStringArray([file])
	var out := PackedStringArray()
	for e in _entries:
		var move := e["res"] as MDSMove
		if move and move.look == res:
			out.append(move.resource_path.get_slice("::", 0))
	return out

## Sets a property of something in the fight.
func set_value(obj: Object, prop: StringName, value: Variant) -> bool:
	return commit("Set %s" % prop, [[obj, prop, value]], false)

func _owner_of(e: Dictionary) -> Object:
	return entry(e["parent"]).get("res")

## Puts [param move] in [param slot] of what is at [param parent_path], at [param index] (-1: the end).
func add_move(move: Resource, parent_path: String, slot: StringName, index := -1) -> bool:
	var parent: Object = entry(parent_path).get("res")
	if not parent or not move:
		return false
	var edit := _insert_edit(parent, slot, move, index)
	return not edit.is_empty() and commit("Add %s" % short_name(move), [edit])

func _insert_edit(parent: Object, slot: StringName, move: Resource, index: int) -> Array:
	var held: Variant = parent.get(slot)
	if held is Array:
		var list: Array = (held as Array).duplicate()
		list.insert(index if index >= 0 and index <= list.size() else list.size(), move)
		return [parent, slot, list]
	if held:
		return []
	return [parent, slot, move]

## Whether [param slot] of what is at [param path] has room for one more.
func has_room(path: String, slot: StringName) -> bool:
	var parent: Object = entry(path).get("res")
	if not parent:
		return false
	var held: Variant = parent.get(slot)
	return held is Array or not held

## Takes out what is at [param path], and everything in it. With [param keep_children] only it goes:
## the moves it holds take its place, in their order ([method keep_children_problem] says when they
## can't).
func remove(path: String, keep_children := false) -> bool:
	var e := entry(path)
	if e.is_empty() or path.is_empty():
		return false
	var held := held_moves(path)
	if not keep_children or held.is_empty():
		return commit("Remove %s" % short_name(e["res"]), [_removal_edit(e)])
	if not keep_children_problem(path).is_empty():
		return false
	return commit("Remove %s, keeping what it holds" % short_name(e["res"]), [_splice_edit(e, held)])

## The moves right under what is at [param path], in the order of its slots.
func held_moves(path: String) -> Array[MDSMove]:
	var out: Array[MDSMove] = []
	var e := entry(path)
	if e.is_empty():
		return out
	var res: Object = e["res"]
	for s in MDSMoveTree.slots_of(res):
		var held: Variant = res.get(s["name"])
		if s["array"]:
			for m: Variant in held:
				if m is MDSMove:
					out.append(m)
		elif held is MDSMove:
			out.append(held)
	return out

## Why what is at [param path] can't be taken out with what it holds left in its place ("": it can).
func keep_children_problem(path: String) -> String:
	var e := entry(path)
	if e.is_empty() or path.is_empty():
		return "There is nothing to remove there."
	var count := held_moves(path).size()
	if count <= 1 or _owner_of(e).get(e["slot"]) is Array:
		return ""
	return "%s holds %d moves, but %s of %s holds only one: remove it with everything in it, or take out all but one of them first." % [
		short_name(e["res"]), count, String(e["slot"]).replace("_", " "), short_name(_owner_of(e))]

## Puts [param moves] where [param e] is, in its place.
func _splice_edit(e: Dictionary, moves: Array[MDSMove]) -> Array:
	var parent := _owner_of(e)
	var held: Variant = parent.get(e["slot"])
	if held is Array:
		var list: Array = (held as Array).duplicate()
		var at: int = e["index"]
		list.remove_at(at)
		for i in moves.size():
			list.insert(at + i, moves[i])
		return [parent, e["slot"], list]
	return [parent, e["slot"], moves[0] if not moves.is_empty() else null]

## Switches the moves at [param paths] on or off ([member MDSMove.enabled]), as one undo step. A
## move switched off is skipped in the fight, with everything in it.
func set_enabled(paths: Array, on: bool) -> bool:
	var edits := []
	var seen := {}
	for p: Variant in paths:
		var res: Object = entry(String(p)).get("res")
		if res is MDSMove and (res as MDSMove).enabled != on and not seen.has(res):
			seen[res] = true
			edits.append([res, &"enabled", on])
	if edits.is_empty():
		return false
	var what: String = short_name(edits[0][0]) if edits.size() == 1 else "%d moves" % edits.size()
	return commit(("Turn on %s" if on else "Turn off %s") % what, edits, false)

## Every move of the fight that is switched off, in all its phases.
func moves_off() -> Array[MDSMove]:
	var out: Array[MDSMove] = []
	var roots: Array = phases() if has_phases() else [root()]
	for r: Object in roots:
		for e in MDSMoveTree.walk(r):
			var m: Object = e["res"]
			if m is MDSMove and not (m as MDSMove).enabled and not m in out:
				out.append(m)
	return out

## Switches every move of the fight back on, as one undo step.
func all_on() -> bool:
	var edits := []
	for m in moves_off():
		edits.append([m, &"enabled", true])
	return not edits.is_empty() and commit("Turn on every move", edits, false)

## Whether the fight skips what is at [param path]: it, or a move it is in, is switched off.
func skipped(path: String) -> bool:
	var at := path
	for i in 256:
		var e := entry(at)
		if e.is_empty():
			return false
		if e["res"] is MDSMove and not (e["res"] as MDSMove).enabled:
			return true
		if at.is_empty():
			return false
		at = e["parent"]
	return false

func _removal_edit(e: Dictionary) -> Array:
	var parent := _owner_of(e)
	var held: Variant = parent.get(e["slot"])
	if held is Array:
		var list: Array = (held as Array).duplicate()
		list.remove_at(e["index"])
		return [parent, e["slot"], list]
	return [parent, e["slot"], null]

## Moves what is at [param path] to [param slot] of what is at [param parent_path]. It can't go inside
## itself.
func move_to(path: String, parent_path: String, slot: StringName, index := -1) -> bool:
	var e := entry(path)
	var to := entry(parent_path)
	if e.is_empty() or to.is_empty() or path.is_empty():
		return false
	if _holds(e["res"], to["res"]):
		return false
	var from_parent := _owner_of(e)
	if from_parent == to["res"] and e["slot"] == slot:
		if e["index"] < 0:
			return false
		var list: Array = (from_parent.get(slot) as Array).duplicate()
		list.remove_at(e["index"])
		list.insert(clampi(index if index >= 0 else list.size(), 0, list.size()), e["res"])
		return commit("Move %s" % short_name(e["res"]), [[from_parent, slot, list]])
	var add := _insert_edit(to["res"], slot, e["res"], index)
	if add.is_empty():
		return false
	return commit("Move %s" % short_name(e["res"]), [_removal_edit(e), add])

## Whether [param outer] is [param inner], or holds it anywhere.
func _holds(outer: Object, inner: Object) -> bool:
	for e in MDSMoveTree.walk(outer):
		if e["res"] == inner:
			return true
	return false

## Puts what [param slot] of [param parent_path] holds in the order of [param order] (old indexes).
func reorder(parent_path: String, slot: StringName, order: Array) -> bool:
	var parent: Object = entry(parent_path).get("res")
	if not parent:
		return false
	var old: Array = parent.get(slot)
	if order.size() != old.size():
		return false
	var list: Array = old.duplicate()
	var same := true
	for i in order.size():
		list[i] = old[int(order[i])]
		same = same and int(order[i]) == i
	return not same and commit("Reorder %s" % slot, [[parent, slot, list]])

## A copy of [param res] sharing nothing with it, however deep. Moves used twice inside it stay the
## one move, used twice.
static func copy_tree(res: Resource, seen := {}) -> Resource:
	if seen.has(res):
		return seen[res]
	var copy := res.duplicate(false)
	seen[res] = copy
	for s in MDSMoveTree.slots_of(res):
		var name: StringName = s["name"]
		if s["array"]:
			var list: Array = (res.get(name) as Array).duplicate()
			for i in list.size():
				if list[i]:
					list[i] = copy_tree(list[i], seen)
			copy.set(name, list)
		elif res.get(name):
			copy.set(name, copy_tree(res.get(name), seen))
	if res is MDSMove:
		for prop: StringName in [&"when", &"cancel_when"]:
			var conditions: Array = (res.get(prop) as Array).duplicate()
			for i in conditions.size():
				if conditions[i]:
					conditions[i] = (conditions[i] as Resource).duplicate()
			copy.set(prop, conditions)
	return copy

## A copy of what is at [param path], right after it (where its place holds only one, nothing).
func duplicate_at(path: String) -> bool:
	var e := entry(path)
	if e.is_empty() or path.is_empty() or e["index"] < 0:
		return false
	return add_move(copy_tree(e["res"]), e["parent"], e["slot"], e["index"] + 1)

## What is at [param path] becomes a copy of its own, so editing it leaves its other uses alone.
func make_unique(path: String) -> bool:
	var e := entry(path)
	if e.is_empty() or path.is_empty():
		return false
	var parent := _owner_of(e)
	var copy := copy_tree(e["res"])
	if e["index"] >= 0:
		var list: Array = (parent.get(e["slot"]) as Array).duplicate()
		list[e["index"]] = copy
		return commit("Make %s unique" % short_name(e["res"]), [[parent, e["slot"], list]])
	return commit("Make %s unique" % short_name(e["res"]), [[parent, e["slot"], copy]])

## Adds a condition to [param move]'s [param list] (when, cancel_when).
# --- Looks ---------------------------------------------------------------------------------------

## Gives the move at [param path] its own [param look] (null: it takes the look of what holds it).
func set_look(path: String, look: MDSMoveLook) -> bool:
	var move := entry(path).get("res") as MDSMove
	if not move or move.look == look:
		return false
	return commit("Set the look of %s" % short_name(move) if look else "Clear the look of %s" % short_name(move), [[move, &"look", look]])

## Gives the move at [param path] a new look from preset [param preset] ([constant
## MDSMoveLook.PRESETS]); "" takes its own look away.
func set_look_preset(path: String, preset: String) -> bool:
	return set_look(path, MDSMoveLook.make(preset) if not preset.is_empty() else null)

## The look the move at [param path] wears without one of its own: that of the nearest move holding
## it that has one. Null: the fighter's [member MDSEnemy.fight_fx], or plain shapes.
func inherited_look(path: String) -> MDSMoveLook:
	var e := entry(path)
	while not e.is_empty() and not String(e["path"]).is_empty():
		e = entry(e["parent"])
		var holder := e.get("res") as MDSMove
		if holder and holder.look:
			return holder.look
	return null

## The moves under the one at [param path] (not it) with a look of their own, which wear that rather
## than its look.
func looks_below(path: String) -> Array[MDSMove]:
	var out: Array[MDSMove] = []
	var e := entry(path)
	if e.is_empty():
		return out
	for under in MDSMoveTree.walk(e["res"]):
		var move := under["res"] as MDSMove
		if move and move != e["res"] and move.look and not move in out:
			out.append(move)
	return out

## Every move under the one at [param path] gives up its own look, so they all wear this one's. One
## undo step.
func share_look(path: String) -> bool:
	var edits: Array = []
	for move in looks_below(path):
		edits.append([move, &"look", null])
	return commit("Give its moves its look", edits)

func add_condition(move: Object, list: StringName, kind := MDSMoveCondition.Kind.PLAYER_NEAR) -> bool:
	var conditions: Array = (move.get(list) as Array).duplicate()
	conditions.append(MDSMoveCondition.make(kind, 200.0 if kind == MDSMoveCondition.Kind.PLAYER_NEAR else 0.0))
	return commit("Add a condition", [[move, list, conditions]])

func remove_condition(move: Object, list: StringName, index: int) -> bool:
	var conditions: Array = (move.get(list) as Array).duplicate()
	conditions.remove_at(index)
	return commit("Remove a condition", [[move, list, conditions]])

## A new phase for the boss: it starts at half the health of the last.
func add_phase() -> bool:
	if not has_phases() or read_only:
		return false
	var list: Array[MDSBossPhase] = phases().duplicate()
	var last := list[-1].health_threshold if not list.is_empty() else 2.0
	list.append(MDSMovePhase.of(last * 0.5, null))
	if not commit("Add a phase", [[target, &"phases", list]]):
		return false
	set_phase(list.size() - 1)
	return true

func remove_phase(index: int) -> bool:
	if not has_phases() or read_only or index < 0 or index >= phases().size():
		return false
	var list: Array[MDSBossPhase] = phases().duplicate()
	list.remove_at(index)
	return commit("Remove a phase", [[target, &"phases", list]])

## Gives the boss the fight of [param recipe], to change. One undo step brings back what it had.
func start_from_recipe(recipe: String) -> bool:
	if not has_phases():
		return false
	var tmp := MDSMoveBoss.new()
	MDSMoveRecipes.setup(tmp, recipe)
	var edits: Array = [[target, &"recipe", ""], [target, &"style", ""]]
	for prop in RECIPE_PROPS:
		edits.append([target, prop, tmp.get(prop)])
	tmp.free()
	var was := read_only
	read_only = false
	var ok := commit("Start from recipe %s" % recipe, edits)
	read_only = was and not ok
	return ok

## Gives the boss or the enemy the fight of the combat style [param style], to change: a boss its
## phases, an enemy its light version. One undo step brings back what it had.
func start_from_style(style: String) -> bool:
	if not is_open() or not MDSCombatStyles.has(style):
		return false
	var edits: Array = [[target, &"style", ""]]
	if target is MDSMoveBoss:
		var tmp := MDSMoveBoss.new()
		MDSCombatStyles.setup_boss(tmp, style)
		edits.append([target, &"recipe", ""])
		for prop in RECIPE_PROPS:
			edits.append([target, prop, tmp.get(prop)])
		edits.append([target, &"fight_fx", tmp.fight_fx])
		tmp.free()
	elif target is MDSMoveEnemy:
		var tmp := MDSMoveEnemy.new()
		MDSCombatStyles.setup_enemy(tmp, style)
		for prop in STYLE_ENEMY_PROPS:
			edits.append([target, prop, tmp.get(prop)])
		tmp.free()
	else:
		return false
	var was := read_only
	read_only = false
	var ok := commit("Start from combat style %s" % style, edits)
	read_only = was and not ok
	return ok

## Whether [method make_editable] has something to copy: a recipe, a combat style or phases built
## in code.
func can_make_editable() -> bool:
	if not read_only or not is_open():
		return false
	if target is MDSMoveEnemy:
		return is_instance_valid(_preview_enemy)
	return has_phases() and not _preview.is_empty()

## Puts a new copy of the library's move [param id] in [param slot] of what is at
## [param parent_path], at [param index] (-1: the end).
func add_from_library(id: String, parent_path: String, slot: StringName, index := -1, power := 1) -> bool:
	if read_only or not MDSMoveLibrary.has(id):
		return false
	return add_move(MDSMoveLibrary.make(id, power), parent_path, slot, index)

## Puts a [code]random_one[/code] holding the library's moves [param ids] in [param slot] of what is
## at [param parent_path]: each time it runs one of them, at random.
func add_random_from_library(ids: Array, parent_path: String, slot: StringName, index := -1, power := 1) -> bool:
	if read_only:
		return false
	var known := ids.filter(func(id: Variant) -> bool: return MDSMoveLibrary.has(String(id)) and String(id) != MDSMoveLibrary.RANDOM_ONE)
	if known.is_empty():
		return false
	return add_move(MDSMoveLibrary.random_of(known, power), parent_path, slot, index)

## Copies a recipe, a combat style or a fight built in code onto the boss or the enemy, to change.
func make_editable() -> bool:
	if read_only and target is MDSMoveEnemy and MDSCombatStyles.has((target as MDSMoveEnemy).style):
		return start_from_style((target as MDSMoveEnemy).style)
	if not read_only or not has_phases() or _preview.is_empty():
		return false
	var boss := target as MDSMoveBoss
	if not boss.recipe.is_empty():
		return start_from_recipe(boss.recipe)
	if MDSCombatStyles.has(boss.style):
		return start_from_style(boss.style)
	var list: Array[MDSBossPhase] = _preview.duplicate()
	read_only = false
	var ok := commit("Make the phases editable", [[target, &"phases", list]])
	read_only = not ok
	return ok

## The tab of the phase a running boss calls [param index], whose threshold is [param threshold]:
## the game sorts phases by health, the list here stays as written.
func tab_of_live_phase(index: int, threshold: float) -> int:
	var list := phases()
	for i in list.size():
		if is_equal_approx(list[i].health_threshold, threshold):
			return i
	return clampi(index, 0, maxi(0, list.size() - 1))

# --- What the graph says about a move ------------------------------------------------------------

## A move's class without the prefix ("Dash"), or a phase's or a node's.
static func short_name(res: Object) -> String:
	if res is Node:
		return String((res as Node).name)
	var script := res.get_script() as Script
	var global := script.get_global_name() if script else &""
	var text := String(global) if global != &"" else res.get_class()
	return text.trim_prefix("MDSMove").trim_prefix("MDS")

## What a condition says, in a few words.
static func describe(c: MDSMoveCondition) -> String:
	var kind := String(MDSMoveCondition.Kind.keys()[c.kind]).to_lower().replace("_", " ")
	var text := kind
	match c.kind:
		MDSMoveCondition.Kind.FLAG:
			text = "flag %s" % c.flag
		MDSMoveCondition.Kind.HEALTH_BELOW, MDSMoveCondition.Kind.CHANCE:
			text = "%s %d%%" % [kind, roundi(c.value * 100.0)]
		MDSMoveCondition.Kind.ALWAYS, MDSMoveCondition.Kind.PLAYER_BEHIND, MDSMoveCondition.Kind.PLAYER_IN_AIR, MDSMoveCondition.Kind.PLAYER_ON_WALL, MDSMoveCondition.Kind.PLAYER_OUTSIDE_ARENA, MDSMoveCondition.Kind.ON_FLOOR, MDSMoveCondition.Kind.AT_WALL:
			pass
		_:
			text = "%s %s" % [kind, _number(c.value)]
	return ("not " + text) if c.invert else text

static func _number(value: float) -> String:
	return String.num(snappedf(value, 0.01)).trim_suffix(".0")

static var _defaults: Dictionary = {}

## The values of [param res] that differ from a new one of its class, each "name value".
static func summary(res: Object, most := 4) -> PackedStringArray:
	var out := PackedStringArray()
	if not res is Resource:
		return out
	var script := res.get_script() as Script
	if not script or not script.can_instantiate():
		return out
	if not _defaults.has(script):
		_defaults[script] = script.new()
	var base: Object = _defaults[script]
	var skip := [&"title", &"when", &"cancel_when", &"attack", &"resource_name", &"moves", &"attack_states"]
	for s in MDSMoveTree.slots_of(res):
		skip.append(s["name"])
	for p: Dictionary in res.get_property_list():
		if not int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE or not int(p["usage"]) & PROPERTY_USAGE_EDITOR:
			continue
		var name := StringName(p["name"])
		if name in skip or res.get(name) == base.get(name) or int(p["type"]) in [TYPE_OBJECT, TYPE_DICTIONARY, TYPE_ARRAY]:
			continue
		out.append("%s %s" % [String(name).replace("_", " "), _shown(p, res.get(name))])
		if out.size() >= most:
			break
	return out

static func _shown(p: Dictionary, value: Variant) -> String:
	if int(p["type"]) == TYPE_INT and int(p["hint"]) == PROPERTY_HINT_ENUM:
		var names := String(p["hint_string"]).split(",")
		var at := int(value)
		if at >= 0 and at < names.size():
			return names[at].get_slice(":", 0).capitalize()
	if value is float:
		return _number(value)
	if value is Vector2:
		return "%d×%d" % [roundi(value.x), roundi(value.y)]
	if value is Color:
		return "#" + (value as Color).to_html(false)
	return str(value)
