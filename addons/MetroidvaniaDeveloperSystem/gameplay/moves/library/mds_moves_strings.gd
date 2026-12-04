@tool
class_name MDSMovesStrings
extends RefCounted
## The library's combo strings, as a fighting game chains them: jabs into a launcher, a special
## into a rush, a flurry into a crushing blow ([MDSMoveLibrary], category "strings").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"jab_jab_uppercut":
			var j := jab(p, K.warn(p, 0.15))
			return K.seq([j, j, launcher(p)] if p > 0 else [j, launcher(p)])
		"sweep_and_stomp":
			var stomp := MDSMoveLeap.of(MDSMove.Anchor.FRONT_OF_PLAYER, 110.0, MDSMoveLeap.EndAt.LANDING, K.warn(p, 0.15))
			stomp.slam_size = Vector2(200, 50)
			stomp.slam_shake = 8.0
			stomp.damage = K.hit(p, 2)
			return K.seq([MDSMoveLibrary.make("ground_sweep", p), stomp])
		"teleport_uppercut":
			var blink := MDSMoveVanish.of(MDSMoveVanish.Mode.VANISH_AND_RETURN, K.warn(p, 0.5), MDSMove.Anchor.FRONT_OF_PLAYER)
			blink.marker_time = K.warn(p, 0.3)
			return K.seq([blink, launcher(p)])
		"spit_and_slide":
			return K.seq([MDSMoveLibrary.make("acid_spit", p), MDSMoveLibrary.make("slide_kick", p)])
		"fireball_rush":
			var ball := MDSMovesSpecials.fireball(p, MDSMoveShoot.Aim.FORWARD)
			ball.recovery = 0.0
			ball.speed = K.fast(p, 520.0)
			var rush := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 760.0), 0.5, 0.05, Vector2(100, 70), K.hit(p, 2))
			return K.typed(K.seq([ball, rush]), "fire")
		"harpoon_and_cleave":
			return K.seq([MDSMoveLibrary.make("harpoon_pull", p), MDSMoveLibrary.make("heavy_overhead", p)])
		"air_juggle":
			var up := MDSMoveLeap.of(MDSMove.Anchor.SELF, 260.0, MDSMoveLeap.EndAt.APEX, 0.05)
			return K.seq([launcher(p), up, K.dive(K.fast(p, 1050.0), 0.15, K.hit(p, 2))])
		"freeze_and_shatter":
			return K.seq([MDSMoveLibrary.make("frost_ball", p), MDSMoveWait.of(0.15), MDSMoveLibrary.make("heavy_overhead", p)])
		"whirlwind_finisher":
			return K.seq([MDSMoveLibrary.make("wind_swirl", p), MDSMoveLibrary.make("cyclone_spin", p)])
		"brutal_flurry":
			var flurry := MDSMoveRepeat.of(jab(p, 0.06), K.more(p, 5))
			var crush := MDSMoveStrike.of(K.warn(p, 0.35), Vector2(170, 140), Vector2(75, -20), K.hit(p, 3), 0.6, 160.0)
			crush.windup_tint = Color(1.0, 0.3, 0.25)
			K.knock(crush, Vector2(700, -360))
			crush.attack.hitstop_ms = 180
			var boom := MDSMoveCue.of(0.0, 14.0)
			boom.punch = 1.15
			return K.seq([jab(p, K.warn(p, 0.2)), flurry, crush, boom])
	return null

## A quick, short punch, after [param windup].
static func jab(p: int, windup: float) -> MDSMoveStrike:
	var j := MDSMoveStrike.of(windup, Vector2(90, 60), Vector2(55, -10), K.hit(p, 1), 0.08, 120.0)
	if windup < 0.1:
		j.windup_tint = Color(0, 0, 0, 0)
	return j

## An uppercut that knocks the player up into the air.
static func launcher(p: int) -> MDSMoveStrike:
	var up := MDSMoveStrike.of(K.warn(p, 0.2), Vector2(110, 200), Vector2(55, -80), K.hit(p, 2), 0.45)
	K.knock(up, Vector2(180, -600))
	return up
