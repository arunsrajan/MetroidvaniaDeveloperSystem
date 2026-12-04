@tool
class_name MDSMovesElements
extends RefCounted
## The library's earth, ice and fire moves: spikes, boulders, quicksand, icicles, geysers and
## meteors ([MDSMoveLibrary], category "elements").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"spike_line":
			var spikes := MDSMoveWave.of(MDSMoveWave.From.SELF, K.fast(p, 700.0), Vector2(50, 130), false, K.hit(p, 1))
			spikes.telegraph = K.warn(p, 0.35)
			spikes.color = K.EARTH
			return K.typed(spikes, "earth")
		"rock_toss":
			var rock := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.LOB_AT_PLAYER, 1, K.fast(p, 420.0), 0.0, K.hit(p, 2))
			rock.drop = 900.0
			rock.radius = 26.0
			rock.windup = K.warn(p, 0.6)
			rock.fuse = 0.05
			rock.burst_vertical = false
			rock.burst_size = Vector2(200, 60)
			rock.color = K.EARTH
			return K.typed(rock, "earth")
		"earth_wall":
			var wall := MDSMoveStrike.of(K.warn(p, 0.4), Vector2(60, 220), Vector2(90, -80), K.hit(p, 1), 0.1)
			wall.active = 0.5
			var shards := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FAN_AT_PLAYER, K.more(p, 5), K.fast(p, 520.0), 0.0, K.hit(p, 1))
			shards.spread = 12.0
			shards.windup = 0.1
			shards.radius = 9.0
			shards.color = K.EARTH
			return K.typed(K.seq([wall, shards]), "earth")
		"quicksand":
			var pit := MDSMoveZones.of(MDSMoveZones.Place.FLOOR_AT_PLAYER, 1, Vector2(220, 30), K.warn(p, 0.5), 2.0, MDSCombatZone.Shape.BOX, K.hit(p, 1))
			pit.color = K.SAND
			var pull := MDSMoveWind.of(K.fast(p, 180.0), true, 2.4)
			pull.windup = 0.4
			return K.typed(K.par([pit, pull]), "earth")
		"frost_nova":
			var nova := MDSMoveZones.of(MDSMoveZones.Place.AT_SELF, 1, Vector2(320, 320), K.warn(p, 0.6), 0.3, MDSCombatZone.Shape.CIRCLE, K.hit(p, 2))
			nova.color = K.ICE
			nova.wait_until_gone = true
			return K.typed(nova, "ice", 220)
		"icicle_row":
			var icicles := MDSMoveZones.of(MDSMoveZones.Place.CEILING_EVEN, K.more(p, 7), Vector2(70, 160), K.warn(p, 0.6), 0.3, MDSCombatZone.Shape.BOX, K.hit(p, 1))
			icicles.interval = 0.08
			icicles.span_room = true
			icicles.color = K.ICE
			return K.typed(icicles, "ice")
		"lava_geyser":
			var geysers := MDSMoveZones.of(MDSMoveZones.Place.FLOOR_AT_PLAYER, K.more(p, 3), Vector2(90, 320), K.warn(p, 0.55), 0.35, MDSCombatZone.Shape.BOX, K.hit(p, 2))
			geysers.interval = 0.45
			geysers.color = K.FIRE
			return K.typed(geysers, "fire")
		"fire_pillar_march":
			var pillars := MDSMoveWave.of(MDSMoveWave.From.SELF, K.fast(p, 480.0), Vector2(70, 200), true, K.hit(p, 1))
			pillars.telegraph = K.warn(p, 0.4)
			pillars.color = K.FIRE
			return K.typed(pillars, "fire")
		"meteor_fall":
			var meteor := MDSMoveShoot.of(MDSMoveShoot.From.CEILING_ABOVE_PLAYER, MDSMoveShoot.Aim.DOWN, 1, K.fast(p, 700.0), 0.0, K.hit(p, 2))
			meteor.marker_time = K.warn(p, 0.8)
			meteor.windup = 0.0
			meteor.radius = 30.0
			meteor.recovery = 1.2
			meteor.fuse = 0.05
			meteor.burst_vertical = false
			meteor.burst_size = Vector2(320, 80)
			meteor.color = K.FIRE
			return K.typed(meteor, "fire")
		"ember_slide":
			var burn := MDSMoveTrail.of(MDSMovesRushes.slide(p), 60.0, Vector2(60, 24), 1.4, K.hit(p, 1))
			burn.shape = MDSCombatZone.Shape.BOX
			burn.color = K.FIRE
			return K.typed(burn, "fire")
	return null
