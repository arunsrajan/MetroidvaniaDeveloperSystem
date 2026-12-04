@tool
class_name MDSMovesSummons
extends RefCounted
## The library's calls for help ([MDSMoveLibrary], category "summons").

const K := preload("res://addons/MetroidvaniaDeveloperSystem/gameplay/moves/library/mds_move_kit.gd")
## The flag [code]call_partner[/code] sets, so it calls only once.
const PARTNER_FLAG := &"partner_called"

static func make(id: String, p: int) -> MDSMove:
	match id:
		"call_flyers":
			var flyers := MDSMoveSummon.of(MDSFlyer, K.more(p, 2), MDSMove.Anchor.CEILING_ABOVE_PLAYER)
			flyers.max_alive = K.more(p, 2)
			return K.weighted(K.seq([flyers, MDSMoveWait.of(0.6)]), 0.7, 6.0)
		"drop_crawlers":
			var crawlers := MDSMoveSummon.of(MDSWalker, K.more(p, 2), MDSMove.Anchor.CEILING_ABOVE_PLAYER)
			crawlers.max_alive = K.more(p, 3)
			return K.weighted(K.seq([crawlers, MDSMoveWait.of(0.5)]), 0.7, 6.0)
		"spawn_turrets":
			var left := MDSMoveSummon.of(MDSTurret, 1, MDSMove.Anchor.ARENA_LEFT)
			left.scatter = 0.0
			left.max_alive = 2
			var right := left.duplicate() as MDSMoveSummon
			right.at = MDSMove.Anchor.ARENA_RIGHT
			return K.weighted(K.seq([left, right, MDSMoveWait.of(0.5)]), 0.5, 10.0)
		"brood_burst":
			var brood := MDSMoveSummon.of(MDSFlyer, K.more(p, 4), MDSMove.Anchor.ARENA_CENTER)
			brood.max_alive = K.more(p, 4)
			brood.wait_for_them = true
			brood.wait_seconds = 6.0
			return K.weighted(brood, 0.5, 12.0)
		"call_partner":
			if p <= 0:
				return K.weighted(MDSMoveSummon.of(MDSWalker, 1, MDSMove.Anchor.CEILING_ABOVE_PLAYER), 0.5, 10.0)
			return partner({"style": "blade_dancer"})
		"ambush_chargers":
			var chargers := MDSMoveSummon.of(MDSCharger, K.more(p, 2), MDSMove.Anchor.BEHIND_PLAYER)
			chargers.scatter = 60.0
			chargers.marker_time = K.warn(p, 0.6)
			chargers.max_alive = K.more(p, 2)
			return K.weighted(chargers, 0.6, 8.0)
		"egg_sac":
			var egg := MDSMoveSummon.of(MDSWalker, 1, MDSMove.Anchor.FLOOR_AT_PLAYER)
			egg.scatter = 0.0
			egg.marker_time = K.warn(p, 1.2)
			egg.marker_color = Color(0.8, 0.9, 0.5, 0.7)
			egg.max_alive = K.more(p, 3)
			return K.weighted(egg, 0.6, 5.0)
		"decoy_clone":
			var hide := MDSMoveVanish.of(MDSMoveVanish.Mode.HIDE, 0.2)
			var decoy := MDSMoveSummon.of(MDSWalker, 1, MDSMove.Anchor.SELF)
			decoy.scatter = 0.0
			decoy.marker_time = 0.0
			decoy.max_alive = 1
			decoy.properties = {"look": MDSEnemy.Look.KNIGHT, "body_color": Color(0.3, 0.3, 0.4), "body_size": Vector2(44, 84)}
			var show := MDSMoveVanish.of(MDSMoveVanish.Mode.SHOW, 0.2, MDSMove.Anchor.ARENA_FAR_SIDE)
			show.marker_time = K.warn(p, 0.4)
			return K.weighted(K.seq([hide, decoy, show]), 0.6, 8.0)
		"guarded_brood":
			var adds := MDSMoveSummon.of(MDSFlyer, K.more(p, 2), MDSMove.Anchor.ABOVE_PLAYER)
			adds.max_alive = K.more(p, 3)
			return K.weighted(K.par([MDSMoveGuard.of(1.6), adds]), 0.5, 10.0)
		"reinforcements":
			var more := MDSMoveSummon.of(MDSWalker, K.more(p, 3), MDSMove.Anchor.CEILING_ABOVE_PLAYER)
			more.max_alive = K.more(p, 3)
			more.when = [K.summons_below(1)]
			more.cooldown = 8.0
			return more
	return null

## Calls a partner, a second fighter the fight won't end without, once, at half health.
## [param properties] are set on it: a [code]style[/code] or [code]recipe[/code] says how it fights.
static func partner(properties: Dictionary, script: Script = null) -> MDSMove:
	var second := MDSMoveSummon.of(script if script else MDSMoveBoss, 1, MDSMove.Anchor.CEILING_ABOVE_PLAYER)
	var props := properties.duplicate()
	if not props.has("respawn"):
		props["respawn"] = MDSEnemy.Respawn.NEVER
	second.properties = props
	second.partner = true
	var mark := MDSMoveCue.of(0.0, 0.0, PARTNER_FLAG)
	var calling := K.seq([MDSMoveCue.of(0.3, 10.0), mark, second, MDSMoveWait.of(0.5)], "call_partner")
	calling.when = [K.health(0.5), K.not_flag(PARTNER_FLAG)]
	calling.weight = 100.0
	return calling
