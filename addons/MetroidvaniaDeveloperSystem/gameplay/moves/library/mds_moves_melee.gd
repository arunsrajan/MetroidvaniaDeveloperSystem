@tool
class_name MDSMovesMelee
extends RefCounted
## The library's cuts and thrusts ([MDSMoveLibrary], category "melee").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"quick_slash":
			return MDSMoveStrike.of(K.warn(p, 0.18), Vector2(110, 70), Vector2(60, 0), K.hit(p, 1), 0.25, 220.0)
		"heavy_overhead":
			var cut := MDSMoveStrike.of(K.warn(p, 0.75), Vector2(170, 150), Vector2(80, -20), K.hit(p, 3), 0.7, 120.0)
			cut.windup_tint = Color(1.0, 0.35, 0.3)
			var shake := MDSMoveCue.of(0.0, 10.0)
			shake.hitstop_ms = 60
			return K.seq([cut, shake])
		"triple_combo":
			var cut := MDSMoveStrike.of(K.warn(p, 0.22), Vector2(130, 100), Vector2(70, -10), K.hit(p, 1), 0.12, 200.0)
			var last := MDSMoveStrike.of(K.warn(p, 0.2), Vector2(160, 120), Vector2(75, -10), K.hit(p, 2), 0.45, 240.0)
			last.cancel_when = [MDSMoveCondition.make(MDSMoveCondition.Kind.PLAYER_BEHIND)]
			return K.seq([cut, cut, last] if p > 0 else [cut, last])
		"spin_cleave":
			var spin := MDSMoveStrike.of(K.warn(p, 0.35), Vector2(200, 200), Vector2.ZERO, K.hit(p, 2), 0.4)
			spin.windup_tint = Color(1.0, 0.8, 0.4)
			return spin
		"lunge_thrust":
			return MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 980.0), 0.3, K.warn(p, 0.35), Vector2(130, 46), K.hit(p, 2))
		"long_lash":
			return MDSMoveStrike.of(K.warn(p, 0.4), Vector2(520, 40), Vector2(280, 0), K.hit(p, 2), 0.4)
		"uppercut":
			var cut := MDSMoveStrike.of(K.warn(p, 0.25), Vector2(90, 220), Vector2(40, -90), K.hit(p, 2), 0.35)
			var hop := MDSMoveLeap.of(MDSMove.Anchor.SELF, 140.0, MDSMoveLeap.EndAt.LANDING, 0.0)
			return K.par([cut, hop])
		"ground_sweep":
			var sweep := MDSMoveStrike.of(K.warn(p, 0.3), Vector2(260, 40), Vector2(110, 0), K.hit(p, 1), 0.35, 160.0)
			sweep.reach_floor = true
			return sweep
		"riposte_guard":
			var flurry := MDSMoveStrike.of(0.04, Vector2(160, 90), Vector2(60, 0), K.hit(p, 2), 0.3, 500.0)
			flurry.windup_tint = Color(0, 0, 0, 0)
			return MDSMoveGuard.of(K.warn(p, 0.7), flurry)
		"backstep_slash":
			var back := MDSMoveDash.of(MDSMoveDash.Aim.AWAY_FROM_PLAYER, 620.0, 0.2, 0.0)
			var lunge := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 1000.0), 0.3, K.warn(p, 0.25), Vector2(110, 60), K.hit(p, 2))
			return K.seq([back, MDSMoveWait.of(0.15), lunge])
	return null
