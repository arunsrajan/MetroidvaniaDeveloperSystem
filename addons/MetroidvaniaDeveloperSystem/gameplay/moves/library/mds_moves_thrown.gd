@tool
class_name MDSMovesThrown
extends RefCounted
## The library's thrown blades, beams, orbs and waves ([MDSMoveLibrary], category "thrown").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"boomerang_blade":
			var blade := MDSMoveThrow.of(MDSMoveThrow.Aim.AT_PLAYER, K.fast(p, 720.0), 480.0, 0.15, -10.0, K.hit(p, 1))
			blade.windup = K.warn(p, 0.35)
			return blade
		"needle_toss":
			var needle := MDSMoveThrow.of(MDSMoveThrow.Aim.FORWARD, K.fast(p, 1300.0), 560.0, K.warn(p, 0.35), 0.0, K.hit(p, 2))
			needle.spins = false
			needle.return_speed = 1600.0
			needle.windup = K.warn(p, 0.4)
			needle.radius = 10.0
			return needle
		"twin_boomerang":
			var low := MDSMoveThrow.of(MDSMoveThrow.Aim.FORWARD, K.fast(p, 680.0), 460.0, 0.15, 10.0, K.hit(p, 1))
			low.windup = K.warn(p, 0.4)
			var high := low.duplicate() as MDSMoveThrow
			high.height = -110.0
			high.distance = 380.0
			high.speed = K.fast(p, 600.0)
			return K.par([low, high])
		"sweeping_beam":
			var beam := MDSMoveBeam.of(MDSMoveBeam.Aim.ANGLE, 1600.0, K.warn(p, 0.8), K.warn(p, 1.0), 85.0, K.hit(p, 2))
			beam.angle = -70.0
			return K.seq([beam, MDSMoveWait.of(0.3)])
		"aimed_laser":
			var beam := MDSMoveBeam.of(MDSMoveBeam.Aim.AT_PLAYER, 1600.0, K.warn(p, 1.0), 0.35, 0.0, K.hit(p, 2))
			beam.width = 30.0
			return K.seq([beam, MDSMoveWait.of(0.3)])
		"laser_cross":
			# Two lines through where the player stands as it starts: one across, one up and down.
			var across := MDSMoveBeam.of(MDSMoveBeam.Aim.ANGLE, 2400.0, K.warn(p, 0.9), 0.4, 0.0, K.hit(p, 2))
			across.from = MDSMove.Anchor.PLAYER
			across.centered = true
			var down := across.duplicate() as MDSMoveBeam
			down.angle = 90.0
			return K.seq([K.par([across, down]), MDSMoveWait.of(0.3)])
		"beam_fan":
			var list: Array = []
			for a in [-35.0, 0.0, 35.0]:
				var beam := MDSMoveBeam.of(MDSMoveBeam.Aim.AT_PLAYER, 1500.0, K.warn(p, 0.55), 0.3, 0.0, K.hit(p, 2))
				beam.angle = a
				list.append(beam)
			return K.seq(list)
		"orbit_shield":
			var orbs := MDSMoveOrbit.of(K.more(p, 6), MDSMoveOrbit.Launch.AT_PLAYER, K.warn(p, 1.4), 100.0, K.hit(p, 1))
			orbs.speed = K.fast(p, 480.0)
			return orbs
		"orb_ring_launch":
			var orbs := MDSMoveOrbit.of(K.more(p, 8), MDSMoveOrbit.Launch.OUTWARD, K.warn(p, 1.0), 90.0, K.hit(p, 1))
			orbs.launch_interval = 0.0
			orbs.speed = K.fast(p, 380.0)
			return orbs
		"ground_wave":
			return MDSMoveWave.of(MDSMoveWave.From.SELF, K.fast(p, 520.0), Vector2(60, 90), true, K.hit(p, 1))
	return null
