@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_puzzle.svg")
class_name MDSPuzzle
extends Node2D
## A puzzle, and the autosave when it is solved. Once every condition of [member solved_when] is met
## (switches' flags, items, abilities, bosses) it is solved for good, and with
## [member save_when_solved] the game saves itself: dying, or loading the save, brings the player back
## to this node with the puzzle done, so solved puzzles are never done again. A bench rested on later
## takes over, as any later save does.
##
## Place it on safe ground, where the player should come back to (its origin is the floor under
## them). A puzzle of several steps can have one for each step.
##
## [member reset_flags] are cleared whenever the room is entered (after dying too) while the puzzle
## isn't solved, so a puzzle left in a hopeless state starts afresh and the solved ones stay.

## It was just solved (not when its room loads with it solved).
signal solved

## All of these solve it: [code]flag:lever_1[/code], [code]flag:level=2[/code],
## [code]item:gear>=3[/code], an ability, [code]boss:<name>[/code], an object that was collected or
## broken for good ([code]object:Room_09/Nest1[/code]).
@export var solved_when: PackedStringArray = []
## A story flag set when it is solved (empty: none), for barriers, quests and dialogue.
@export var flag := "":
	set(v):
		flag = v
		if flag.strip_edges().is_empty():
			if has_meta(&"mds_grants"):
				remove_meta(&"mds_grants")
		else:
			set_meta(&"mds_grants", PackedStringArray(["flag:" + MDSGameplay.normalize_id(flag)]))
## Saves the game when it is solved, and brings the player back here after dying.
@export var save_when_solved := true
## Story flags cleared as the room is entered while it isn't solved.
@export var reset_flags: PackedStringArray = []
## Shown when the game saved (empty: nothing).
# l10n: game
@export var saved_text := "Progress saved"

var _game: MDSWorldGame
var _kit: MDSGameplay
var _checking := false

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_kit = MDSGameplay.find_from(self)
	_game = _kit.get_game() if _kit else MDSWorldGame.instance
	if not _game:
		return
	_game.room_loaded.connect(_on_room_loaded)
	_game.ability_gained.connect(func(_a: String) -> void: _check_soon())
	_game.defeated.connect(func(_id: String, _boss: String) -> void: _check_soon())
	_game.completion_changed.connect(_check_soon)
	if _kit:
		_kit.flag_changed.connect(func(_f: String, _v: Variant) -> void: _check_soon())
		_kit.item_changed.connect(func(_id: String, _n: int) -> void: _check_soon())

## Whether it was solved, now or in the save.
func is_solved() -> bool:
	return _game != null and _game.is_object_stored(self)

## Solves it now, whatever its conditions (from game code).
func solve() -> void:
	if not _game or is_solved():
		return
	_game.store_object(self)
	if _kit and not flag.strip_edges().is_empty():
		_kit.set_flag(flag)
	solved.emit()
	if save_when_solved and _game.save_game(self) == OK and _kit and not saved_text.is_empty():
		_kit.notice.emit(MDSGameText.t(saved_text))

## Where the player comes back to ([MDSWorldGame] asks it when it saves here).
func get_spawn_position() -> Vector2:
	var half := 32.0
	if _game and _game.player and _game.player.has_method(&"get_spawn_extent"):
		half = (_game.player.call(&"get_spawn_extent") as Vector2).y
	return global_position + Vector2(0, -half - 1.0)

## Whether its room is the one the player is in: one loaded around it can't take their place.
func _in_current_room() -> bool:
	return is_inside_tree() and _game.room_node != null and _game.room_node.is_ancestor_of(self)

func _on_room_loaded(_room: String) -> void:
	if not _in_current_room():
		return
	if _kit and not is_solved():
		for f in reset_flags:
			if _kit.flags.has(MDSGameplay.normalize_id(f)):
				_kit.set_flag(f, false)
	_check_soon()

## Once, after everything that changes with it this frame.
func _check_soon() -> void:
	if not _checking:
		_checking = true
		_check.call_deferred()

func _check() -> void:
	_checking = false
	if solved_when.is_empty() or not _in_current_room() or is_solved():
		return
	for c in solved_when:
		if not _game.is_condition_met(c):
			return
	solve()

func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var c := Color(0.55, 0.9, 0.75)
	draw_line(Vector2(-24, 0), Vector2(24, 0), c, 3.0)
	draw_rect(Rect2(-14, -64, 28, 60), Color(c, 0.25))
	draw_rect(Rect2(-14, -64, 28, 60), c, false, 2.0)
