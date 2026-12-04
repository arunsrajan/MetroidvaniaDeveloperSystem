@tool
class_name MDSMovesZones
extends RefCounted
## The library's columns, spikes, blasts and walls ([MDSMoveLibrary], category "zones").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"pillar_eruption":
			var pillars := zones(p, MDSMoveZones.Place.FLOOR_RANDOM, 5, Vector2(90, 420), 0.65, 0.35, MDSCombatZone.Shape.BOX)
			pillars.interval = 0.25
			pillars.color = Color(1.0, 0.45, 0.2)
			return pillars
		"floor_spikes":
			var spikes := zones(p, MDSMoveZones.Place.FLOOR_EVEN, 7, Vector2(70, 70), 0.7, 0.4, MDSCombatZone.Shape.BOX)
			spikes.interval = 0.0
			spikes.color = Color(0.85, 0.85, 0.9)
			return spikes
		"lightning_strikes":
			var bolt := zones(p, MDSMoveZones.Place.AT_PLAYER, 3, Vector2(70, 700), 0.6, 0.2, MDSCombatZone.Shape.BOX)
			bolt.interval = 0.45
			bolt.color = Color(0.7, 0.85, 1.0)
			bolt.shake = 4.0
			return bolt
		"nova_blast":
			var nova := zones(p, MDSMoveZones.Place.AT_SELF, 1, Vector2(340, 340), 0.7, 0.3, MDSCombatZone.Shape.CIRCLE)
			nova.color = Color(1.0, 0.85, 0.5)
			nova.shake = 8.0
			nova.damage = K.hit(p, 2)
			nova.wait_until_gone = true
			return nova
		"mine_field":
			var mines := zones(p, MDSMoveZones.Place.AROUND_PLAYER, 5, Vector2(80, 80), 1.2, 0.3, MDSCombatZone.Shape.CIRCLE)
			mines.interval = 0.1
			mines.color = Color(1.0, 0.4, 0.4)
			return mines
		"crushing_ceiling":
			var blocks := zones(p, MDSMoveZones.Place.CEILING_EVEN, 6, Vector2(80, 260), 0.8, 0.35, MDSCombatZone.Shape.BOX)
			blocks.interval = 0.12
			blocks.span_room = true
			blocks.color = Color(0.6, 0.6, 0.65)
			blocks.shake = 5.0
			return blocks
		"thorn_walls":
			var walls := zones(p, MDSMoveZones.Place.CEILING_RANDOM, 2, Vector2(50, 520), 0.8, 8.0, MDSCombatZone.Shape.BOX)
			walls.hits_to_break = 3
			walls.span_room = true
			walls.color = Color(0.45, 0.75, 0.35)
			return K.seq([walls, MDSMoveWait.of(0.8)])
		"flood_floor":
			var flood := zones(p, MDSMoveZones.Place.FLOOR_EVEN, 1, Vector2(4000, 60), 1.3, 0.5, MDSCombatZone.Shape.BOX)
			flood.color = Color(0.35, 0.6, 1.0)
			flood.wait_until_gone = true
			return flood
		"rune_circles":
			var runes := zones(p, MDSMoveZones.Place.AT_PLAYER, 3, Vector2(170, 170), 0.8, 0.3, MDSCombatZone.Shape.CIRCLE)
			runes.interval = 0.55
			runes.color = Color(0.8, 0.5, 1.0)
			return runes
		"closing_walls":
			var walls := MDSMoveWave.of(MDSMoveWave.From.ARENA_WALLS, K.fast(p, 300.0), Vector2(50, 300), true, K.hit(p, 2))
			walls.telegraph = K.warn(p, 0.6)
			walls.color = Color(0.9, 0.4, 0.5)
			return walls
	return null

static func zones(p: int, place: MDSMoveZones.Place, base_count: int, size: Vector2, telegraph: float, active: float, shape: MDSCombatZone.Shape) -> MDSMoveZones:
	return MDSMoveZones.of(place, K.more(p, base_count), size, K.warn(p, telegraph), active, shape, K.hit(p, 1))
