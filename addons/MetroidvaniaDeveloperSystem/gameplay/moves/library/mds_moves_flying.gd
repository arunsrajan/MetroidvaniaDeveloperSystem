@tool
class_name MDSMovesFlying
extends RefCounted
## The library's flights, swoops and dives ([MDSMoveLibrary], category "flying"). Best for those
## that don't fall (off [member MDSEnemy.uses_gravity]).

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")

static func make(id: String, p: int) -> MDSMove:
	match id:
		"swoop_dive":
			var rise := MDSMoveFly.of(MDSMove.Anchor.ABOVE_PLAYER, K.fast(p, 520.0), Vector2(0, -60))
			return K.seq([rise, K.dive(K.fast(p, 760.0), 0.5, K.hit(p, 1)), MDSMoveWait.of(0.5, 0.3)])
		"hover_above":
			var hover := MDSMoveFly.of(MDSMove.Anchor.ABOVE_PLAYER, K.fast(p, 300.0), Vector2(0, -40), 2.0)
			hover.follow = true
			hover.fix_target = false
			hover.arrive_within = 1.0
			return hover
		"kamikaze_ram":
			var ram := MDSMoveFly.of(MDSMove.Anchor.PLAYER, K.fast(p, 560.0), Vector2.ZERO, 1.6)
			ram.follow = true
			ram.fix_target = false
			ram.hit_size = Vector2(70, 60)
			ram.damage = K.hit(p, 2)
			return K.seq([MDSMoveWait.of(K.warn(p, 0.4)), ram, MDSMoveWait.of(0.5)])
		"figure_eight":
			var left := MDSMoveFly.of(MDSMove.Anchor.ARENA_LEFT, K.fast(p, 620.0), Vector2(0, -120))
			left.hit_size = Vector2(70, 60)
			left.damage = K.hit(p, 1)
			var right := left.duplicate() as MDSMoveFly
			right.target = MDSMove.Anchor.ARENA_RIGHT
			var mid := left.duplicate() as MDSMoveFly
			mid.target = MDSMove.Anchor.ARENA_CENTER
			mid.offset = Vector2(0, 40)
			return K.seq([left, right, mid])
		"ceiling_perch":
			var up := MDSMoveFly.of(MDSMove.Anchor.CEILING_ABOVE_SELF, 700.0)
			return K.seq([up, MDSMoveWait.of(K.warn(p, 0.8), 0.4)])
		"strafing_run":
			var across := MDSMoveFly.of(MDSMove.Anchor.ARENA_FAR_SIDE, K.fast(p, 480.0), Vector2(0, -160), 3.0)
			var bombs := MDSMoveShoot.of(MDSMoveShoot.From.SELF, MDSMoveShoot.Aim.DOWN, K.more(p, 5), 200.0, 0.3, K.hit(p, 1))
			bombs.windup = 0.2
			bombs.drop = 600.0
			bombs.fuse = 0.5
			bombs.burst_size = Vector2(60, 160)
			bombs.color = Color(1.0, 0.7, 0.3)
			var rise := MDSMoveFly.of(MDSMove.Anchor.ARENA_NEAR_SIDE, 600.0, Vector2(0, -160))
			return K.seq([rise, K.par([across, bombs], true)])
		"dive_and_return":
			var home := MDSMoveFly.of(MDSMove.Anchor.HOME, 520.0)
			return K.seq([K.dive(K.fast(p, 820.0), 0.3, K.hit(p, 1)), home])
		"buzz_jitter":
			var buzz := MDSMoveFly.of(MDSMove.Anchor.PLAYER, K.fast(p, 420.0), Vector2(0, -90), 0.35)
			buzz.hit_size = Vector2(50, 50)
			buzz.damage = K.hit(p, 1)
			var side := buzz.duplicate() as MDSMoveFly
			side.target = MDSMove.Anchor.BEHIND_PLAYER
			side.offset = Vector2(0, -120)
			return MDSMoveRepeat.of(K.pick([buzz, side]), K.more(p, 4))
		"orbit_hover":
			var away := MDSMoveFly.of(MDSMove.Anchor.ARENA_FAR_SIDE, 520.0, Vector2(0, -140))
			var ring := MDSMoveShoot.of(MDSMoveShoot.From.RING_AROUND_SELF, MDSMoveShoot.Aim.AT_PLAYER, K.more(p, 4), 460.0, 0.18, K.hit(p, 1))
			ring.windup = K.warn(p, 0.4)
			return K.seq([away, ring])
		"plummet_slam":
			var over := MDSMoveFly.of(MDSMove.Anchor.ABOVE_PLAYER, K.fast(p, 620.0), Vector2(0, -120))
			var drop := MDSMoveDash.of(MDSMoveDash.Aim.ANGLE, K.fast(p, 1100.0), 0.8, K.warn(p, 0.35), Vector2(80, 80), K.hit(p, 2))
			drop.angle = 90.0
			drop.keep_gravity = false
			drop.wall_shake = 8.0
			var splash := MDSMoveZones.of(MDSMoveZones.Place.AT_SELF, 1, Vector2(220, 220), 0.0, 0.2, MDSCombatZone.Shape.CIRCLE, K.hit(p, 1))
			return K.seq([over, drop, splash, MDSMoveWait.of(0.5)])
	return null
