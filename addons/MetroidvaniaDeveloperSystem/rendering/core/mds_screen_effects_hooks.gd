@icon("res://addons/MetroidvaniaDeveloperSystem/assets/labels_mds.png")
class_name MDSScreenEffectsHooks
extends Node
## Plays [MDSScreenEffects] from the Gameplay Kit's events, without code: a red pulse when the
## player loses health, a heartbeat at low health, grey on death, an impact when a boss fight
## starts. Put one in the game scene (Scenes > Rendering > Add screen-effect hooks); it finds the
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

var _health := -1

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
