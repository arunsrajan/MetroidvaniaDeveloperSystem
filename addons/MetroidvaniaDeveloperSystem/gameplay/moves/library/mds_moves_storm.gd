@tool
class_name MDSMovesStorm
extends RefCounted
## The library's wind and storm moves: whirlwinds, gusts, thunder and hail ([MDSMoveLibrary],
## category "storm").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"wind_swirl":
			var twister := MDSMoveWave.of(MDSMoveWave.From.SELF, K.fast(p, 380.0), Vector2(90, 220), false, K.hit(p, 1))
			twister.telegraph = K.warn(p, 0.4)
			twister.distance = 900.0
			twister.color = K.WIND
			var pull := MDSMoveWind.of(K.fast(p, 240.0), true, 2.4)
			pull.windup = twister.telegraph
			return K.typed(K.par([twister, pull]), "wind")
		"twin_tornadoes":
			var twisters := MDSMoveWave.of(MDSMoveWave.From.ARENA_WALLS, K.fast(p, 300.0), Vector2(80, 200), true, K.hit(p, 1))
			twisters.telegraph = K.warn(p, 0.5)
			twisters.color = K.WIND
			return K.typed(twisters, "wind")
		"cyclone_spin":
			var first := spin(K.warn(p, 0.35), p)
			var more := MDSMoveRepeat.of(spin(0.05, p), K.more(p, 3))
			var pull := MDSMoveWind.of(K.fast(p, 200.0), true, 1.4)
			pull.windup = first.windup
			return K.typed(K.par([K.seq([first, more]), pull]), "wind")
		"gale_push":
			var gust := MDSMoveWind.of(K.fast(p, 520.0), false, 0.9)
			var rush := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 950.0), 0.4, K.warn(p, 0.2), Vector2(110, 60), K.hit(p, 2))
			return K.typed(K.seq([gust, rush]), "wind")
		"thunder_clap":
			var clap := MDSMoveCue.of(0.1, 8.0)
			var blast := MDSMoveZones.of(MDSMoveZones.Place.AT_SELF, 1, Vector2(300, 300), K.warn(p, 0.5), 0.25, MDSCombatZone.Shape.CIRCLE, K.hit(p, 2))
			blast.color = K.BOLT
			blast.wait_until_gone = true
			return K.typed(K.seq([clap, blast, bolts(p, K.more(p, 2), 70.0, 0.35, 1)]), "lightning")
		"rolling_thunder":
			var line := MDSMoveZones.of(MDSMoveZones.Place.FLOOR_EVEN, K.more(p, 8), Vector2(110, 400), K.warn(p, 0.45), 0.2, MDSCombatZone.Shape.BOX, K.hit(p, 1))
			line.interval = 0.12
			line.span_room = true
			line.color = K.BOLT
			return K.typed(line, "lightning")
		"hail_storm":
			var hail := MDSMoveShoot.of(MDSMoveShoot.From.CEILING_RANDOM, MDSMoveShoot.Aim.DOWN, K.more(p, 8), K.fast(p, 640.0), 0.1, K.hit(p, 1))
			hail.marker_time = K.warn(p, 0.45)
			hail.windup = 0.0
			hail.recovery = 0.5
			hail.radius = 8.0
			hail.color = K.ICE
			return K.typed(hail, "ice")
		"chain_lightning":
			var big := bolts(p, 1, 180.0, 0.7, K.hit(p, 2))
			return K.typed(K.seq([bolts(p, K.more(p, 3), 60.0, 0.3, K.hit(p, 1)), big]), "lightning")
		"air_dash_slash":
			var up := MDSMoveLeap.of(MDSMove.Anchor.SELF, 240.0, MDSMoveLeap.EndAt.APEX, K.warn(p, 0.15))
			var slash := MDSMoveDash.of(MDSMoveDash.Aim.AT_PLAYER, K.fast(p, 1000.0), 0.4, K.warn(p, 0.15), Vector2(150, 60), K.hit(p, 2))
			slash.keep_gravity = false
			slash.skid = 0.2
			return K.typed(K.seq([up, slash]), "wind")
		"dust_devil":
			var devil := MDSMoveThrow.of(MDSMoveThrow.Aim.FORWARD, K.fast(p, 520.0), 520.0, 0.5, 0.0, K.hit(p, 1))
			devil.radius = 34.0
			devil.windup = K.warn(p, 0.4)
			devil.color = K.SAND
			return K.typed(devil, "wind")
	return null

## A cut all round itself after [param windup].
static func spin(windup: float, p: int) -> MDSMoveStrike:
	var s := MDSMoveStrike.of(windup, Vector2(220, 180), Vector2.ZERO, K.hit(p, 1), 0.1)
	s.active = 0.15
	if windup < 0.1:
		s.windup_tint = Color(0, 0, 0, 0)
	return s

## [param count] bolts from the ceiling to the floor where the player stands, one after another,
## [param width] wide, each after a warning of [param telegraph] (at its power).
static func bolts(p: int, count: int, width: float, telegraph: float, damage: int) -> MDSMoveZones:
	var z := MDSMoveZones.of(MDSMoveZones.Place.FLOOR_AT_PLAYER, count, Vector2(width, 400), K.warn(p, telegraph), 0.18, MDSCombatZone.Shape.BOX, damage)
	z.interval = 0.35
	z.span_room = true
	z.color = K.BOLT
	return z
