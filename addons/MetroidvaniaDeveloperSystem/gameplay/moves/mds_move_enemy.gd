@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_enemy.svg")
class_name MDSMoveEnemy
extends MDSEnemy
## An ordinary enemy that fights with moves ([MDSMove]): it waits until it sees the player, then runs
## [member moves]. Inherit it and override [method _make_moves] to build them in code.

signal move_cue(cue: StringName)

## What it does in a fight, usually an [MDSMovePick] of its attacks.
@export var moves: MDSMove
## It waits to see the player. Off: it starts at once.
@export var wait_to_see := true
## A way to fight from [MDSCombatStyles] (its light version: its look and moves), used when
## [member moves] is empty.
@export_custom(PROPERTY_HINT_ENUM_SUGGESTION, "blade_dancer,iron_juggernaut,leaping_brute,sky_hunter,hive_queen,burrowing_wyrm,spellweaver,sentinel_turret,storm_herald,thorn_matron,pinball_roller,phantom_assassin,glaive_warden,tide_colossus,ember_dervish,crawler_swarm,gunslinger,gravity_tyrant,twin_blades,void_sovereign") var style := ""

func _ready() -> void:
	# Its style's look first: its body is built from it.
	if not Engine.is_editor_hint() and not moves and not style.is_empty():
		MDSCombatStyles.setup_enemy(self, style)
	super()

func _fight_roots() -> Array:
	if moves:
		return [moves]
	if not style.is_empty():
		return [MDSCombatStyles.enemy_moves(style)]
	return [_make_moves()]

## Its moves, when [member moves] is empty.
func _make_moves() -> MDSMove:
	return MDSMoveWait.of(0.5)

func _make_states() -> Array[Node]:
	var fight := MDSMoveState.make(&"Fight", moves if moves else _make_moves())
	resume_state = &"Fight"
	if not wait_to_see:
		return [fight]
	return [Waiting.new().named(), fight]

class Waiting extends MDSEnemyState:
	func named() -> Waiting:
		name = "Waiting"
		return self
	func physics_update(delta: float) -> void:
		enemy.fall(delta)
		enemy.halt(delta)
		enemy.move()
		if enemy.sees_player():
			go(&"Fight")
