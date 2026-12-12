@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSScreenEffectsHooks
extends Node
## Plays [MDSScreenEffects] from the Gameplay Kit's events, without code: a red pulse when the
## player loses health, a heartbeat at low health, grey on death, an impact when a boss fight
## starts, a streak on a dash, a burst of light when an ability is gained, a short dip into the
## dark when the player walks into a darker room. Put one in the game scene (Scenes > Rendering > Add screen-effect hooks); it finds the
## game's [MDSGameplay] by itself. Needs a running [MDSPipeline] (a Look on the room).

## The Gameplay Kit hub. Empty: the running game's.
@export var gameplay: MDSGameplay
## A red vignette pulse when the player loses health, stronger for bigger hits.
@export var hurt_on_damage := true
## A heartbeat at the screen's edges at or under this share of health (0: never).
@export_range(0.0, 1.0, 0.05) var low_health_below := 0.34
## The picture drains to grey when the player dies (and comes back on the next life).
@export var grey_on_death := true
## A burst of color split when a boss fight starts.
@export var impact_on_boss := true
## Motion blur along a dash or an air dash.
@export var streak_on_dash := true
## A radial blur, a flash and a burst of light when an ability is gained.
@export var burst_on_ability := true
## The picture dips darker for a moment on entering a darker room (eyes adjusting).
@export var dip_on_darker_room := true

var _health := -1
var _player: Node2D

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_connect.call_deferred()

func _connect() -> void:
	if not gameplay:
		gameplay = MDSGameplay.find_from(self)
	if not gameplay:
		push_warning("MDSScreenEffectsHooks: no MDSGameplay found; nothing will play.")
		return
	gameplay.player_health_changed.connect(_on_health)
	gameplay.player_died.connect(_on_died)
	gameplay.boss_started.connect(_on_boss)
	var game := gameplay.game
	if game:
		game.ability_gained.connect(_on_ability)
		game.room_changed.connect(_on_room)
		_player = game.player
		if _player and _player.has_signal(&"state_changed"):
			_player.state_changed.connect(_on_state)

## The player's state changed: a dash streaks.
func _on_state(_from: StringName, to: StringName) -> void:
	if not streak_on_dash or not to in [&"Dash", &"AirDash"]:
		return
	var dir := Vector2.ZERO
	if _player and "velocity" in _player:
		dir = _player.get("velocity")
	if dir.length() < 1.0 and _player and "facing" in _player:
		dir = Vector2(float(_player.get("facing")), 0.0)
	MDSScreenEffects.of(self).streak(dir if dir != Vector2.ZERO else Vector2.RIGHT, 1.0, 0.22)

func _on_ability(_ability: String) -> void:
	if not burst_on_ability:
		return
	var fx := MDSScreenEffects.of(self)
	fx.radial_blur(_player.global_position if is_instance_valid(_player) else Vector2.INF, 1.0, 0.5)
	fx.flash(Color(1.0, 0.97, 0.9), 0.3, 0.45)
	fx.exposure_pulse(0.8, 0.9)

func _on_room(from_room: String, to_room: String) -> void:
	var game := gameplay.game if gameplay else null
	if not dip_on_darker_room or game == null or from_room.is_empty():
		return
	var before := game.get_darkness(from_room)
	var after := game.get_darkness(to_room)
	if after > before + 0.1:
		MDSScreenEffects.of(self).exposure_pulse(-1.2 * (after - before), 0.8)

func _on_health(current: int, max_health: int) -> void:
	var fx := MDSScreenEffects.of(self)
	if hurt_on_damage and _health >= 0 and current < _health:
		fx.hurt(clampf(0.6 + 0.4 * float(_health - current), 0.6, 1.5))
	if current > 0 and grey_on_death:
		fx.set_desaturate(0.0, 0.6) # alive again
	_health = current
	var share := float(current) / maxf(float(max_health), 1.0)
	if low_health_below > 0.0 and current > 0 and share <= low_health_below:
		fx.set_low_health(clampf(1.0 - share / low_health_below * 0.6, 0.3, 1.0))
	else:
		fx.set_low_health(0.0)

func _on_died() -> void:
	var fx := MDSScreenEffects.of(self)
	fx.set_low_health(0.0)
	if grey_on_death:
		fx.set_desaturate(1.0, 1.2)

func _on_boss(_boss: String) -> void:
	if impact_on_boss:
		MDSScreenEffects.of(self).impact(1.2, 0.5)
