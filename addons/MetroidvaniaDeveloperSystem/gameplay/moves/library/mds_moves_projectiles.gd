@tool
class_name MDSMovesProjectiles
extends RefCounted
## The library's shots, volleys and bombs ([MDSMoveLibrary], category "projectiles").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"aimed_volley":
			return shots(p, MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.AT_PLAYER, 3, 460.0, 0.2)
		"fan_spread":
			var fan := shots(p, MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FAN_AT_PLAYER, 5, 420.0, 0.0)
			fan.spread = 16.0
			return fan
		"rapid_fire":
			var rapid := shots(p, MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.AT_PLAYER, 12, 560.0, 0.07)
			rapid.radius = 7.0
			rapid.windup = K.warn(p, 0.5)
			return rapid
		"lob_mortar":
			var lob := shots(p, MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FAN_AT_PLAYER, 3, 520.0, 0.25)
			lob.spread = 12.0
			lob.drop = 700.0
			lob.radius = 13.0
			lob.color = Color(1.0, 0.6, 0.3)
			return lob
		"radial_burst":
			var burst := shots(p, MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.ALL_AROUND, 12, 380.0, 0.0)
			burst.windup = K.warn(p, 0.45)
			burst.recovery = 0.5
			return burst
		"ring_volley":
			var ring := shots(p, MDSMoveShoot.From.RING_AROUND_SELF, MDSMoveShoot.Aim.AT_PLAYER, 6, 480.0, 0.12)
			ring.windup = K.warn(p, 0.5)
			return ring
		"sniper_shot":
			var snipe := shots(p, MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.AT_WHERE_PLAYER_WAS, 1, 1400.0, 0.0)
			snipe.windup = K.warn(p, 0.9)
			snipe.radius = 8.0
			snipe.damage = K.hit(p, 2)
			snipe.color = Color(1.0, 0.95, 0.6)
			return snipe
		"bouncing_bombs":
			var bombs := shots(p, MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FAN_AT_PLAYER, 3, 460.0, 0.12)
			bombs.spread = 30.0
			bombs.drop = 400.0
			bombs.bounces = 2
			bombs.fuse = 0.8
			bombs.knockable = true
			bombs.lifetime = 4.0
			bombs.color = Color(0.9, 0.9, 0.4)
			return bombs
		"ceiling_rain":
			var rain := shots(p, MDSMoveShoot.From.CEILING_RANDOM, MDSMoveShoot.Aim.DOWN, 6, 620.0, 0.14)
			rain.marker_time = K.warn(p, 0.5)
			rain.windup = 0.0
			rain.recovery = 0.6
			rain.color = Color(0.7, 0.65, 0.6)
			return rain
		"homing_orbs":
			var orbs := shots(p, MDSMoveShoot.From.RING_AROUND_SELF, MDSMoveShoot.Aim.UP, 3, 260.0, 0.3)
			orbs.homing = 120.0 if p > 0 else 80.0
			orbs.homing_seconds = 2.2
			orbs.lifetime = 4.5
			orbs.radius = 13.0
			orbs.windup = K.warn(p, 0.5)
			orbs.color = Color(0.6, 0.85, 1.0)
			return orbs
	return null

## Shots of [param base_count] at [param p].
static func shots(p: int, from: MDSMoveShoot.From, aim: MDSMoveShoot.Aim, base_count: int, speed: float, interval: float) -> MDSMoveShoot:
	var s := MDSMoveShoot.of(from, aim, K.more(p, base_count), K.fast(p, speed), interval, K.hit(p, 1))
	s.windup = K.warn(p, 0.3)
	return s
