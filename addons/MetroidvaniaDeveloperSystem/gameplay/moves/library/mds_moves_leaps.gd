@tool
class_name MDSMovesLeaps
extends RefCounted
## The library's hops, leaps and slams ([MDSMoveLibrary], category "leaps").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"hop_toward":
			var hop := MDSMoveLeap.of(MDSMove.Anchor.FRONT_OF_PLAYER, 120.0, MDSMoveLeap.EndAt.LANDING, K.warn(p, 0.15))
			hop.offset = Vector2(0, 0)
			hop.slam_size = Vector2(60, 40)
			hop.damage = K.hit(p, 1)
			return hop
		"leap_slam":
			return slam(p, MDSMove.Anchor.PLAYER, 300.0, Vector2(220, 60), 8.0)
		"triple_hop":
			var hop := MDSMoveLeap.of(MDSMove.Anchor.FRONT_OF_PLAYER, 150.0, MDSMoveLeap.EndAt.LANDING, K.warn(p, 0.12))
			hop.slam_size = Vector2(90, 40)
			hop.damage = K.hit(p, 1)
			return MDSMoveRepeat.of(hop, K.more(p, 3))
		"apex_dive":
			var up := MDSMoveLeap.of(MDSMove.Anchor.SELF, 320.0, MDSMoveLeap.EndAt.APEX, K.warn(p, 0.15))
			return K.seq([up, K.dive(K.fast(p, 1000.0), 0.2, K.hit(p, 2))])
		"center_quake":
			var quake := slam(p, MDSMove.Anchor.FLOOR_AT_CENTER, 380.0, Vector2(320, 60), 12.0)
			var rocks := MDSMoveShoot.of(MDSMoveShoot.From.CEILING_RANDOM, MDSMoveShoot.Aim.DOWN, K.more(p, 5), 620.0, 0.12, K.hit(p, 1))
			rocks.marker_time = 0.5
			rocks.windup = 0.0
			rocks.color = Color(0.7, 0.6, 0.5)
			return K.seq([quake, rocks, MDSMoveWait.of(0.4)])
		"wall_bounce_dive":
			var to_side := MDSMoveLeap.of(MDSMove.Anchor.ARENA_FAR_SIDE, 260.0, MDSMoveLeap.EndAt.APEX, K.warn(p, 0.15))
			var across := MDSMoveDash.of(MDSMoveDash.Aim.AT_PLAYER, K.fast(p, 900.0), 0.8, K.warn(p, 0.25), Vector2(80, 70), K.hit(p, 2))
			across.keep_gravity = false
			across.skid = 0.3
			return K.seq([to_side, across])
		"falling_crush":
			var gone := MDSMoveVanish.of(MDSMoveVanish.Mode.VANISH_AND_RETURN, K.warn(p, 0.7), MDSMove.Anchor.CEILING_ABOVE_PLAYER)
			gone.marker_time = K.warn(p, 0.5)
			var drop := MDSMoveDash.of(MDSMoveDash.Aim.ANGLE, K.fast(p, 1200.0), 0.6, 0.15, Vector2(90, 90), K.hit(p, 3))
			drop.angle = 90.0
			drop.keep_gravity = false
			drop.wall_shake = 10.0
			var land := MDSMoveCue.of(0.3, 10.0)
			return K.seq([gone, drop, land])
		"shockwave_slam":
			var wave := MDSMoveWave.of(MDSMoveWave.From.SELF, K.fast(p, 560.0), Vector2(60, 80), true, K.hit(p, 1))
			wave.telegraph = 0.0
			return K.seq([slam(p, MDSMove.Anchor.PLAYER, 320.0, Vector2(200, 60), 10.0), wave])
		"body_splash":
			return slam(p, MDSMove.Anchor.PLAYER, 520.0, Vector2(380, 80), 14.0)
		"stomp_chain":
			var stomp := MDSMoveLeap.of(MDSMove.Anchor.SELF, 90.0, MDSMoveLeap.EndAt.LANDING, K.warn(p, 0.2))
			stomp.slam_size = Vector2(240, 50)
			stomp.slam_shake = 8.0
			stomp.damage = K.hit(p, 1)
			var debris := MDSMoveShoot.of(MDSMoveShoot.From.CEILING_RANDOM, MDSMoveShoot.Aim.DOWN, K.more(p, 2), 600.0, 0.0, 1)
			debris.marker_time = 0.45
			debris.windup = 0.0
			debris.recovery = 0.1
			debris.color = Color(0.7, 0.6, 0.5)
			return MDSMoveRepeat.of(K.seq([stomp, debris]), K.more(p, 3))
	return null

## A leap onto [param target] that lands with a slam of [param size].
static func slam(p: int, target: MDSMove.Anchor, height: float, size: Vector2, shake: float) -> MDSMoveLeap:
	var l := MDSMoveLeap.of(target, height, MDSMoveLeap.EndAt.LANDING, K.warn(p, 0.25))
	l.slam_size = size
	l.slam_shake = shake
	l.damage = K.hit(p, 2)
	return l
