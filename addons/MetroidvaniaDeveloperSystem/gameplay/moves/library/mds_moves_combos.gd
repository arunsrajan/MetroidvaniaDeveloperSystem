@tool
class_name MDSMovesCombos
extends RefCounted
## The library's strings of moves and finishers ([MDSMoveLibrary], category "combos"). Each is made
## of other moves of the library.

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"fencer_flurry":
			return K.seq([_m("lunge_thrust", p), _m("triple_combo", p), _m("retreat_hop", p), MDSMoveWait.of(0.3)])
		"slam_and_shockwave":
			return K.seq([_m("shockwave_slam", p), MDSMoveWait.of(0.4)])
		"dive_rain":
			return K.seq([_m("swoop_dive", p), _m("ceiling_rain", p)])
		"dash_beam":
			var back := MDSMoveDash.of(MDSMoveDash.Aim.AWAY_FROM_PLAYER, 760.0, 0.3, 0.0)
			back.damage = 0
			return K.seq([back, _m("aimed_laser", p)])
		"orbit_dive":
			var orbs := MDSMoveOrbit.of(K.more(p, 5), MDSMoveOrbit.Launch.AT_PLAYER, 0.9, 90.0, K.hit(p, 1))
			return K.seq([orbs, _m("swoop_dive", p)])
		"bomb_juggle":
			var up := MDSMoveLeap.of(MDSMove.Anchor.SELF, 320.0, MDSMoveLeap.EndAt.APEX, K.warn(p, 0.15))
			return K.seq([up, _m("bouncing_bombs", p), MDSMoveWait.of(0.5)])
		"pillar_chase":
			var bolt := MDSMoveZones.of(MDSMoveZones.Place.AT_PLAYER, 1, Vector2(80, 700), K.warn(p, 0.55), 0.2, MDSCombatZone.Shape.BOX, K.hit(p, 1))
			bolt.color = Color(1.0, 0.55, 0.25)
			return MDSMoveRepeat.of(K.seq([bolt, MDSMoveWait.of(0.15)]), K.more(p, 4))
		"burrow_barrage":
			return K.seq([_m("burrow_ambush", p), _m("radial_burst", p)])
		"whirlwind_dash":
			var whirl := MDSMoveDash.of(MDSMoveDash.Aim.TOWARD_PLAYER, K.fast(p, 620.0), 1.5, K.warn(p, 0.35), Vector2(90, 100), K.hit(p, 2))
			whirl.bounces = 2
			whirl.stop_at_wall = false
			var offshoots := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.FAN_AT_PLAYER, K.more(p, 3), 420.0, 0.0, K.hit(p, 1))
			offshoots.spread = 45.0
			offshoots.drop = 500.0
			offshoots.windup = 0.05
			return K.seq([whirl, offshoots, MDSMoveWait.of(0.5)])
		"desperation_storm":
			var rain := _m("ceiling_rain", p) as MDSMoveShoot
			rain.count = K.more(p, 10)
			var nova := _m("nova_blast", p)
			var beam := _m("sweeping_beam", p)
			return K.seq([MDSMoveCue.of(0.4, 8.0), K.par([rain, nova, beam]), MDSMoveWait.of(0.8)])
	return null

static func _m(id: String, p: int) -> MDSMove:
	return MDSMoveLibrary.make(id, p)
