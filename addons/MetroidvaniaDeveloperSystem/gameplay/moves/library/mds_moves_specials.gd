@tool
class_name MDSMovesSpecials
extends RefCounted
## The library's ranged specials, as a fighting game has them: spit, fireballs, frost, breath and
## a harpoon on a chain ([MDSMoveLibrary], category "specials").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"acid_spit":
			# A spray of bubbles, not one glob.
			var glob := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.LOB_AT_PLAYER, [4, 5, 7][p], K.fast(p, 460.0), 0.03, K.hit(p, 1))
			glob.drop = 900.0
			glob.spread = 6.0
			glob.radius = 8.0
			glob.windup = K.warn(p, 0.35)
			glob.color = K.ACID
			return K.typed(K.par([glob, puddle(p, K.warn(p, 0.85), 1.6 if p < 2 else 2.4)]), "acid")
		"fireball_toss":
			return K.typed(fireball(p, MDSMoveShoot.Aim.FORWARD), "fire")
		"double_fireball":
			var first := fireball(p, MDSMoveShoot.Aim.FORWARD)
			first.recovery = 0.1
			var second := fireball(p, MDSMoveShoot.Aim.AT_PLAYER)
			second.windup = K.warn(p, 0.2)
			return K.typed(K.seq([first, second]), "fire")
		"frost_ball":
			var ball := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.AT_PLAYER, 1, K.fast(p, 300.0), 0.0, K.hit(p, 2))
			ball.radius = 16.0
			ball.windup = K.warn(p, 0.45)
			ball.lifetime = 5.0
			ball.color = K.ICE
			return K.typed(ball, "ice", 220)
		"fire_breath":
			var breath := MDSMoveBeam.of(MDSMoveBeam.Aim.ANGLE, 300.0, K.warn(p, 0.45), 0.9 if p < 2 else 1.3, -18.0, K.hit(p, 1))
			breath.angle = 12.0
			breath.width = 90.0
			breath.color = K.FIRE
			return K.typed(breath, "fire")
		"harpoon_pull":
			var spear := MDSMoveThrow.of(MDSMoveThrow.Aim.AT_PLAYER, K.fast(p, 980.0), 520.0, 0.15, 0.0, K.hit(p, 1))
			spear.spins = false
			spear.radius = 10.0
			spear.windup = K.warn(p, 0.35)
			spear.color = Color(0.85, 0.8, 0.7)
			var drag := MDSMoveWind.of(K.fast(p, 620.0), true, 0.45)
			drag.windup = 0.0
			var cut := MDSMoveStrike.of(0.12, Vector2(130, 90), Vector2(60, 0), K.hit(p, 2), 0.4)
			return K.seq([spear, drag, cut])
		"spark_lance":
			var lance := MDSMoveBeam.of(MDSMoveBeam.Aim.ANGLE, 360.0, K.warn(p, 0.35), 0.7, 0.0, K.hit(p, 2))
			lance.width = 30.0
			lance.color = K.BOLT
			return K.typed(lance, "lightning")
		"venom_fan":
			var fan := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FAN_AT_PLAYER, K.more(p, 3), K.fast(p, 480.0), 0.0, K.hit(p, 1))
			fan.spread = 14.0
			fan.drop = 700.0
			fan.radius = 11.0
			fan.windup = K.warn(p, 0.4)
			fan.color = K.ACID
			return K.typed(fan, "acid")
		"bouncing_skull":
			var skull := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FORWARD, 1, K.fast(p, 420.0), 0.0, K.hit(p, 1))
			skull.drop = 900.0
			skull.bounces = K.more(p, 3)
			skull.lifetime = 4.0
			skull.radius = 15.0
			skull.windup = K.warn(p, 0.35)
			skull.color = Color(0.92, 0.88, 0.78)
			return skull
		"frost_ray":
			var ray := MDSMoveBeam.of(MDSMoveBeam.Aim.ANGLE, 1000.0, K.warn(p, 0.6), 0.6, 0.0, K.hit(p, 1))
			ray.from = MDSMove.Anchor.FLOOR_AT_SELF
			ray.offset = Vector2(0, -18)
			ray.width = 28.0
			ray.color = K.ICE
			return K.typed(ray, "ice", 180)
	return null

## A fireball aimed [param aim].
static func fireball(p: int, aim: MDSMoveShoot.Aim) -> MDSMoveShoot:
	var ball := MDSMoveShoot.of(MDSMoveShoot.From.SELF, aim, 1, K.fast(p, 620.0), 0.0, K.hit(p, 2))
	ball.radius = 16.0
	ball.windup = K.warn(p, 0.4)
	ball.color = K.FIRE
	return ball

## A pool of acid on the floor under the player, warning for [param telegraph] seconds and burning
## for [param seconds].
static func puddle(p: int, telegraph: float, seconds: float) -> MDSMoveZones:
	var pool := MDSMoveZones.of(MDSMoveZones.Place.FLOOR_AT_PLAYER, 1, Vector2(160, 24), telegraph, seconds, MDSCombatZone.Shape.BOX, K.hit(p, 1))
	pool.color = K.ACID
	return pool
