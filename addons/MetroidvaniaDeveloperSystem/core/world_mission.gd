@tool
class_name MDSWorldMission
extends MDSDungeonMission
## A mission for a whole world of areas (biomes): which area each ability is found in, which
## locked door leads into each area, and where the areas meet. The areas are reached in the
## order of [member MDSDungeonMission.areas]; each one after the first is entered through a
## door locked by an ability or key found before it, and the abilities found later open
## branches in earlier areas, so the player goes back to them (see [MDSDungeonMission]).
##
## On top of that, [member world_loops] adds passages between neighbouring areas (locked by
## what the player already has when they reach the later one), one-way back toward the earlier
## area when [member one_way_links] is on, so the world isn't a chain.
## [codeblock]
## var w := MDSWorldMission.new()
## w.seed_value = 7
## w.areas = [{"name": "Hollow Cavern", "biome": "cavern", "size": 10},
##            {"name": "Mossy Overgrowth", "biome": "overgrown", "size": 12},
##            {"name": "Drowned Grotto", "biome": "flooded", "size": 12}]
## w.abilities = ["dash", "wall_jump", "double_jump"]
## var result := w.generate()   # {ok, mission, report, attempts, world}
## [/codeblock]

## 0 to 1: the chance two neighbouring areas get one more passage between them.
var world_loops := 0.5
## Whether those passages are one-way, from the later area back to the earlier one.
var one_way_links := false


func build(attempt := 0) -> void:
	super.build(attempt)
	_world_loops()


## [method MDSDungeonMission.generate], plus [code]world[/code]: [method summary] of the result.
func generate() -> Dictionary:
	var result := super.generate()
	result["world"] = summary(result.mission, result.report)
	return result


func to_dict() -> Dictionary:
	var d := super.to_dict()
	var info: Array = []
	for a: Dictionary in _area_list():
		info.append({"name": str(a.get("name", "")), "biome": str(a.get("biome", "")), "size": int(a.get("size", 0))})
	d["area_info"] = info
	return d


## The world at the level of areas, from a mission ([method to_dict]) and its report
## ([method MDSDungeonLocks.verify]): {areas: [{name, biome, rooms, spheres (the spheres the
## player is in it), found (what is found there), entered_with (what the doors into it from
## earlier areas need)}],
## links: [{from, to (area indices), requires, one_way, kind}]}.
static func summary(mission: Dictionary, report: Dictionary) -> Dictionary:
	var info: Array = mission.get("area_info", [])
	var sphere_of: Dictionary = report.get("sphere_of", {})
	var out_areas: Array = []
	for i in info.size():
		out_areas.append({"name": info[i].name, "biome": info[i].biome, "rooms": 0, "spheres": [], "found": [], "entered_with": []})
	for n: Dictionary in mission.nodes:
		var a: Dictionary = out_areas[n.area]
		a.rooms += 1
		var s := int(sphere_of.get(n.id, -1))
		if s >= 0 and not s in a.spheres:
			a.spheres.append(s)
		for g in n.grants:
			if not str(g).begins_with("boss:") and not g in a.found:
				a.found.append(g)
	for a: Dictionary in out_areas:
		a.spheres.sort()
	var links: Array = []
	for e: Dictionary in mission.edges:
		var aa: int = mission.nodes[e.a].area
		var ab: int = mission.nodes[e.b].area
		if aa == ab:
			continue
		links.append({"from": aa, "to": ab, "requires": e.requires, "one_way": e.one_way, "kind": e.kind})
		for r in e.requires:
			if not r in out_areas[ab].entered_with and e.kind == "area" and aa < ab:
				out_areas[ab].entered_with.append(r)
	return {"areas": out_areas, "links": links}


## Passages between neighbouring areas: from a room of area i's first region to a room of
## area i - 1, locked like the door into area i (one-way back when that door needs a key).
func _world_loops() -> void:
	var n_areas := _area_list().size()
	for i in range(1, n_areas):
		if _rng.randf() >= world_loops:
			continue
		var first_region := -1
		for n: Dictionary in nodes:
			if n.area == i and (first_region < 0 or int(n.region) < first_region):
				first_region = n.region
		# Locked like the door into area i, so it never skips it. A key opens one door only, so
		# behind a key (or no lock) the passage is one-way back to area i - 1 instead.
		var lock := region_locks[first_region] if first_region >= 0 and first_region < region_locks.size() else ""
		var one_way := one_way_links or lock.is_empty() or lock.begins_with("item:")
		var later: Array = nodes.filter(func(n: Dictionary) -> bool: return n.area == i and n.region == first_region and n.role == "normal" and degree(n.id) < MAX_DEGREE)
		# Into the region area i is entered from, which the player has always been through.
		var back_region := region_from[first_region] if first_region > 0 and first_region < region_from.size() else -1
		var earlier: Array = nodes.filter(func(n: Dictionary) -> bool: return n.area == i - 1 and n.region == back_region and n.role == "normal" and degree(n.id) < MAX_DEGREE)
		if later.is_empty() or earlier.is_empty():
			continue
		var a: int = later[_rng.randi_range(0, later.size() - 1)].id
		var b: int = earlier[_rng.randi_range(0, earlier.size() - 1)].id
		if int(hops_from([a]).get(b, 0)) < 3:
			continue
		_add_edge(a, b, [] if one_way else [lock], "area", one_way)
