@tool
class_name MDSMovesCharges
extends RefCounted
## The library's charges and dashes ([MDSMoveLibrary], category "charges").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"bull_rush":
			var rush := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 820.0), 1.6, K.warn(p, 0.55), Vector2(90, 80), K.hit(p, 2))
			rush.wall_shake = 12.0
			return K.seq([rush, MDSMoveWait.of(0.6)])
		"ricochet_charge":
			var rush := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 760.0), 2.4, K.warn(p, 0.45), Vector2(90, 80), K.hit(p, 2))
			rush.bounces = K.more(p, 2)
			rush.wall_shake = 8.0
			return rush
		"stutter_dash":
			var dash := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 900.0), 0.18, 0.05, Vector2(90, 60), K.hit(p, 1))
			return MDSMoveRepeat.of(K.seq([dash, MDSMoveWait.of(K.warn(p, 0.28))]), K.more(p, 3))
		"skid_charge":
			var rush := MDSMoveDash.of(MDSMoveDash.Aim.AT_PLAYER, K.fast(p, 860.0), 0.6, K.warn(p, 0.4), Vector2(90, 60), K.hit(p, 2))
			rush.skid = 0.6
			return rush
		"diagonal_dive":
			var up := MDSMoveLeap.of(MDSMove.Anchor.SELF, 260.0, MDSMoveLeap.EndAt.APEX, K.warn(p, 0.1))
			return K.seq([up, K.dive(K.fast(p, 1000.0), 0.15, K.hit(p, 2))])
		"rolling_ball":
			var roll := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 700.0), 2.6, K.warn(p, 0.4), Vector2(80, 80), K.hit(p, 1))
			roll.bounces = K.more(p, 3)
			roll.stop_at_wall = false
			return roll
		"blink_strike":
			var gone := MDSMoveVanish.of(MDSMoveVanish.Mode.VANISH_AND_RETURN, K.warn(p, 0.45), MDSMove.Anchor.BEHIND_PLAYER)
			gone.marker_time = K.warn(p, 0.3)
			var cut := MDSMoveStrike.of(K.warn(p, 0.2), Vector2(130, 90), Vector2(60, 0), K.hit(p, 2), 0.35)
			return K.seq([gone, cut])
		"afterimage_dash":
			var dash := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 980.0), 0.55, K.warn(p, 0.35), Vector2(90, 60), K.hit(p, 2))
			return MDSMoveTrail.of(dash, 60.0, Vector2(64, 64), K.warn(p, 0.9), 1)
		"sprint_leap":
			var run := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 680.0), 0.45, K.warn(p, 0.3), Vector2(80, 70), K.hit(p, 1))
			var leap := MDSMoveLeap.of(MDSMove.Anchor.PLAYER, 260.0, MDSMoveLeap.EndAt.LANDING, 0.0)
			leap.slam_size = Vector2(160, 50)
			leap.damage = K.hit(p, 2)
			return K.seq([run, leap])
		"retreat_hop":
			var back := MDSMoveDash.of(MDSMoveDash.Aim.AWAY_FROM_PLAYER, 640.0, 0.24, 0.0)
			back.damage = 0
			return back
	return null
