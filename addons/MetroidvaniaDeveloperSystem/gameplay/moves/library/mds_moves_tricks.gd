@tool
class_name MDSMovesTricks
extends RefCounted
## The library's burrows, teleports, gusts and roars ([MDSMoveLibrary], category "tricks").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")
## The flag [code]enrage[/code] sets.
const ENRAGED := &"enraged"

static func make(id: String, p: int) -> MDSMove:
	match id:
		"burrow_ambush":
			var dig := MDSMoveBurrow.of(K.warn(p, 1.2), K.fast(p, 420.0), Vector2(110, 260), K.hit(p, 2))
			dig.telegraph = K.warn(p, 0.4)
			return K.seq([dig, MDSMoveWait.of(0.4)])
		"burrow_arc":
			var dig := MDSMoveBurrow.of(K.warn(p, 0.9), K.fast(p, 460.0), Vector2(100, 220), K.hit(p, 2))
			dig.hop = 680.0
			var arc := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.ALL_AROUND, K.more(p, 6), 360.0, 0.0, K.hit(p, 1))
			arc.drop = 420.0
			arc.windup = 0.25
			arc.color = Color(0.75, 0.6, 0.4)
			return K.seq([dig, arc, MDSMoveWait.of(0.4)])
		"vanish_reposition":
			var away := MDSMoveVanish.of(MDSMoveVanish.Mode.VANISH_AND_RETURN, K.warn(p, 0.6), MDSMove.Anchor.ARENA_FAR_SIDE)
			away.marker_time = K.warn(p, 0.35)
			return away
		"teleport_barrage":
			var blink := MDSMoveVanish.of(MDSMoveVanish.Mode.VANISH_AND_RETURN, K.warn(p, 0.35), MDSMove.Anchor.ABOVE_PLAYER)
			blink.offset = Vector2(220, -40)
			blink.marker_time = 0.2
			var other := blink.duplicate() as MDSMoveVanish
			other.offset = Vector2(-220, -40)
			var shot := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.AT_PLAYER, K.more(p, 2), K.fast(p, 520.0), 0.12, K.hit(p, 1))
			shot.windup = K.warn(p, 0.3)
			return MDSMoveRepeat.of(K.seq([K.pick([blink, other]), shot]), K.more(p, 3))
		"wind_gust":
			var gust := MDSMoveWind.of(K.fast(p, 420.0), false, K.warn(p, 1.5))
			return K.seq([gust, MDSMoveWait.of(0.3)])
		"vortex_pull":
			var pull := MDSMoveWind.of(K.fast(p, 300.0), true, 1.4)
			var nova := MDSMoveZones.of(MDSMoveZones.Place.AT_SELF, 1, Vector2(260, 260), K.warn(p, 0.5), 0.3, MDSCombatZone.Shape.CIRCLE, K.hit(p, 2))
			nova.color = Color(0.6, 0.45, 1.0)
			nova.wait_until_gone = true
			return K.seq([pull, nova])
		"roar":
			var shout := MDSMoveCue.of(0.6, 12.0)
			shout.punch = 1.15
			shout.hitstop_ms = 80
			var push := MDSMoveWind.of(520.0, false, 0.4)
			push.windup = 0.0
			return K.par([shout, push])
		"taunt_wait":
			var wait := MDSMoveWait.of(K.warn(p, 0.9), 0.4)
			wait.face_player = true
			return K.seq([MDSMoveCue.of(0.05), wait])
		"armor_up":
			var guard := MDSMoveGuard.of(1.6)
			guard.tint = Color(0.6, 0.7, 0.9)
			return guard
		"enrage":
			var shout := MDSMoveCue.of(0.8, 10.0, ENRAGED)
			shout.punch = 1.2
			return shout
	return null
