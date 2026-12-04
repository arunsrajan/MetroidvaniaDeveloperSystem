@tool
class_name MDSMovesRushes
extends RefCounted
## The library's rushes and kicks, as a fighting game has them: zig-zag leaps, body launches,
## slides, dive kicks and rolls ([MDSMoveLibrary], category "rushes").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"zig_zag_slam":
			var left := zig(p, Vector2(-180, 0))
			var right := zig(p, Vector2(180, 0))
			var slam := MDSMoveLeap.of(MDSMove.Anchor.PLAYER, 360.0, MDSMoveLeap.EndAt.LANDING, K.warn(p, 0.2))
			slam.slam_size = Vector2(260, 60)
			slam.slam_shake = 10.0
			slam.damage = K.hit(p, 2)
			return K.seq([left, right, slam] if p > 0 else [left, slam])
		"torpedo_launch":
			var torpedo := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 1150.0), 0.7, K.warn(p, 0.5), Vector2(120, 50), K.hit(p, 2))
			torpedo.keep_gravity = false
			torpedo.wall_shake = 8.0
			return torpedo
		"shoulder_charge":
			var charge := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 820.0), 0.35, K.warn(p, 0.3), Vector2(90, 90), K.hit(p, 2))
			return K.knock(charge, Vector2(640, -320))
		"slide_kick":
			return slide(p)
		"drill_kick":
			var up := MDSMoveLeap.of(MDSMove.Anchor.SELF, 300.0, MDSMoveLeap.EndAt.APEX, K.warn(p, 0.15))
			var drill := MDSMoveDash.of(MDSMoveDash.Aim.ANGLE, K.fast(p, 1100.0), 0.6, K.warn(p, 0.2), Vector2(70, 70), K.hit(p, 2))
			drill.angle = 50.0
			drill.keep_gravity = false
			drill.wall_shake = 6.0
			return K.seq([up, drill])
		"flying_knee":
			var knee := MDSMoveDash.of(MDSMoveDash.Aim.ANGLE, K.fast(p, 900.0), 0.32, K.warn(p, 0.25), Vector2(90, 90), K.hit(p, 2))
			knee.angle = -20.0
			knee.skid = 0.15
			return knee
		"wheel_kick_rush":
			var first := MDSMoveStrike.of(K.warn(p, 0.3), Vector2(120, 90), Vector2(60, -10), K.hit(p, 1), 0.05, 300.0)
			var kick := MDSMoveStrike.of(0.08, Vector2(120, 90), Vector2(60, -10), K.hit(p, 1), 0.05, 300.0)
			kick.windup_tint = Color(0, 0, 0, 0)
			return K.seq([first, MDSMoveRepeat.of(kick, K.more(p, 3))])
		"dive_stomp":
			var up := MDSMoveLeap.of(MDSMove.Anchor.SELF, 380.0, MDSMoveLeap.EndAt.APEX, K.warn(p, 0.2))
			var stomp := K.dive(K.fast(p, 1250.0), 0.1, K.hit(p, 2))
			stomp.wall_shake = 10.0
			var quake := MDSMoveWave.of(MDSMoveWave.From.SELF, K.fast(p, 520.0), Vector2(50, 50), true, K.hit(p, 1))
			quake.telegraph = 0.0
			quake.distance = 360.0
			return K.seq([up, stomp, quake])
		"rising_flame_kick":
			var kick := MDSMoveStrike.of(K.warn(p, 0.25), Vector2(100, 240), Vector2(40, -110), K.hit(p, 2), 0.4, 300.0)
			kick.active = 0.35
			var rise := MDSMoveLeap.of(MDSMove.Anchor.SELF, 260.0, MDSMoveLeap.EndAt.LANDING, kick.windup)
			return K.typed(K.knock(K.par([kick, rise]), Vector2(160, -620)), "fire")
		"spiked_roll":
			var roll := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 820.0), 1.4, K.warn(p, 0.45), Vector2(90, 90), K.hit(p, 2))
			roll.bounces = K.more(p, 2)
			roll.stop_at_wall = false
			var spikes := MDSMoveTrail.of(roll, 80.0, Vector2(60, 26), 1.2, K.hit(p, 1))
			spikes.shape = MDSCombatZone.Shape.BOX
			spikes.color = Color(0.85, 0.8, 0.7)
			return spikes
	return null

## A short hop to beside the player, [param offset] from them.
static func zig(p: int, offset: Vector2) -> MDSMoveLeap:
	var hop := MDSMoveLeap.of(MDSMove.Anchor.PLAYER, 200.0, MDSMoveLeap.EndAt.LANDING, K.warn(p, 0.12))
	hop.offset = offset
	hop.slam_size = Vector2(80, 40)
	hop.damage = K.hit(p, 1)
	return hop

## A low slide along the floor at the player.
static func slide(p: int) -> MDSMoveDash:
	var s := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 900.0), 0.45, K.warn(p, 0.3), Vector2(140, 30), K.hit(p, 1))
	s.skid = 0.25
	return s
