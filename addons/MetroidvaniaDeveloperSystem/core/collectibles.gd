@tool
class_name MDSCollectibles
extends RefCounted
## The collectibles index: every item, upgrade, ability and secret wall a player can find, room by
## room, so the map can mark what is still to find and the game can count completion without
## loading every room.
##
## The World panel's scan writes it into the world file, under each room:
## [codeblock]
## "rooms": {"Greenhouse_02": {..., "collectibles": [
##     {"id": "Greenhouse_02/Pickups/RedKey", "kind": "item", "item": "red_key", "position": [412, 300]},
##     {"id": "Greenhouse_02/SecretWall", "kind": "secret", "position": [980, 420]}]}}
## [/codeblock]
## [code]id[/code] is the object id [method MDSWorldGame.store_object] keeps once it is taken
## ([method object_id]), [code]position[/code] is in the room scene. A game whose world has no
## index (never scanned) builds it from the room scenes the first time it needs it ([method scan_room]).
##
## Kinds: [code]item[/code] ([MDSPickup]), [code]health[/code], [code]mana[/code], [code]slot[/code]
## (the upgrades), [code]currency[/code] (a persistent [MDSCurrencyPickup]), [code]ability[/code]
## ([MDSAbilityPickup]), [code]map[/code] ([MDSMapPickup]) and [code]secret[/code] (an
## [MDSBreakable] wall with no requirement). A pickup that isn't [member MDSPickup.persistent] comes
## back every visit, so it is left out (and the Issues tab says so, [method loose_pickups]).

## The room value holding a room's list.
const KEY := "collectibles"
## The world setting saying what counts toward completion ([method weights]).
const SETTING := "completion"
## The kinds that count as items toward completion (currency and secrets are counted apart).
const ITEM_KINDS: PackedStringArray = ["item", "health", "mana", "slot", "ability", "map"]
## The marker icon and colour each kind shows on the map (the marker kinds' look).
const KIND_ICONS := {
	"item": "gem", "health": "gem", "mana": "gem", "slot": "gem", "currency": "dot",
	"ability": "star", "map": "flag", "secret": "door",
}

## The id [method MDSWorldGame.store_object] keeps for [param node] in the room [param room]
## whose scene root is [param root]: "room/path/from/root", or the node's [code]mds_object_id[/code]
## metadata when it has one.
static func object_id(room: String, node: Node, root: Node) -> String:
	if MDSLegacy.has_meta_key(node, &"mds_object_id"):
		return str(MDSLegacy.get_meta_key(node, &"mds_object_id"))
	var path := String(root.get_path_to(node)) if root and (root == node or root.is_ancestor_of(node)) else String(node.name)
	return "%s/%s" % [room, path]

## The kind of collectible [param node] is ("": not one).
static func kind_of(node: Node) -> String:
	if node is MDSMapPickup:
		return "map" if (node as MDSPickup).persistent else ""
	if node is MDSPickup:
		var p := node as MDSPickup
		if not p.persistent:
			return ""
		if p is MDSHealthUpgrade:
			return "health"
		if p is MDSManaUpgrade:
			return "mana"
		if p is MDSSlotUpgrade:
			return "slot"
		if p is MDSCurrencyPickup:
			return "currency"
		return "item"
	if node is MDSAbilityPickup:
		return "ability"
	if node is MDSSecretCover:
		return "secret"
	if node is MDSBreakable:
		var b := node as MDSBreakable
		return "secret" if b.kind == "wall" and b.requires.is_empty() else ""
	return ""

## [param node]'s entry, in the room [param room] whose scene root is [param root] (empty when
## it isn't a collectible).
static func entry_for(room: String, node: Node, root: Node) -> Dictionary:
	var kind := kind_of(node)
	if kind.is_empty():
		return {}
	var at := _local_position(node, root)
	var e := {"id": object_id(room, node, root), "kind": kind, "position": [snappedf(at.x, 0.01), snappedf(at.y, 0.01)]}
	var item := ""
	if node is MDSPickup:
		item = (node as MDSPickup).get_item_id()
	elif node is MDSAbilityPickup:
		item = (node as MDSAbilityPickup).get_ability_id()
	if node is MDSMapPickup and not (node as MDSMapPickup).area.is_empty():
		e.area = (node as MDSMapPickup).area
	if not item.is_empty():
		e.item = item
	return e

## Every collectible under [param root] (a room scene's root), in tree order.
static func collect(room: String, root: Node) -> Array:
	var out: Array = []
	_walk(room, root, root, out)
	return out

static func _walk(room: String, node: Node, root: Node, out: Array) -> void:
	var e := entry_for(room, node, root)
	if not e.is_empty():
		out.append(e)
	for c in node.get_children():
		_walk(room, c, root, out)

## The pickups under [param root] that come back every visit: paths (from the root) of the
## [MDSPickup] nodes that aren't persistent.
static func loose_pickups(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for n in root.find_children("*", "", true, false):
		if is_loose(n):
			out.append(String(root.get_path_to(n)))
	return out

## Whether [param node] is a pickup placed in a room that comes back every visit (not
## [member MDSPickup.persistent]; currency, which is meant to, aside).
static func is_loose(node: Node) -> bool:
	return node is MDSPickup and not (node as MDSPickup).persistent and not node is MDSCurrencyPickup

## Builds [param room]'s list from its scene file (without adding it to a tree).
static func scan_room(world: MDSWorld, room: String) -> Array:
	var path := world.get_scene_path(room)
	if path.is_empty() or not ResourceLoader.exists(path):
		return []
	var packed := load(path) as PackedScene
	if not packed:
		return []
	var root := packed.instantiate(PackedScene.GEN_EDIT_STATE_DISABLED)
	if not root:
		return []
	var out := collect(room, root)
	root.free()
	return out

## Whether [param world] has an index (any room scanned).
static func has_index(world: MDSWorld) -> bool:
	for id in world.get_room_ids():
		if world.get_room(id).has(KEY):
			return true
	return false

## [param room]'s entries from the index ([] when it has none).
static func of_room(world: MDSWorld, room: String) -> Array:
	var list: Variant = world.get_room(room).get(KEY, [])
	return list if list is Array else []

## Writes [param lists] (room id -> entries, as [method collect] gives) into [param world]'s rooms.
## Returns whether anything changed (save the world then). A room with no collectibles keeps
## an empty list, so it counts as scanned.
static func write_index(world: MDSWorld, lists: Dictionary) -> bool:
	var changed := false
	for id: String in lists:
		if not world.has_room(id):
			continue
		var list: Array = lists[id]
		var room: Dictionary = world.data.rooms[id]
		if room.has(KEY) and JSON.stringify(room[KEY]) == JSON.stringify(list):
			continue
		room[KEY] = list.duplicate(true)
		changed = true
	if changed:
		world.changed.emit()
	return changed

## The entries of the scene database (scene path -> scan metadata, with "items" from the scan)
## by room: room id -> entries, for the rooms whose scene was scanned.
static func lists_from_scan(world: MDSWorld, db: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id in world.get_room_ids():
		var p := world.get_scene_path(id)
		if p.is_empty() or not db.has(p) or not (db[p] as Dictionary).has("items"):
			continue
		var list: Array = []
		for e: Dictionary in db[p].items:
			var copy := e.duplicate(true)
			copy.id = _with_room(str(copy.get("id", "")), id)
			list.append(copy)
		out[id] = list
	return out

# Scanned entries carry ids made with the room "" ("/Path"); the room id goes in front.
static func _with_room(id: String, room: String) -> String:
	return room + id if id.begins_with("/") else id

## Totals of [param world]'s index: {items, secrets, currency, bosses, rooms, by_area: {area: same}}.
## Each total is {total, found} when [param found] (object ids taken -> true), [param bosses]
## (boss names beaten, lower case -> true) and [param visited] (room ids -> true) are given.
## [param lists] (room id -> entries, [method lists_from_scan]) stands in for the index's.
static func totals(world: MDSWorld, found: Dictionary = {}, bosses: Dictionary = {}, visited: Dictionary = {}, lists: Dictionary = {}) -> Dictionary:
	var all := _blank()
	var by_area: Dictionary = {}
	for id in world.get_room_ids():
		var area := world.get_room_area(id)
		if not by_area.has(area):
			by_area[area] = _blank()
		var parts: Array = [all, by_area[area]]
		for t: Dictionary in parts:
			t.rooms.total += 1
			if visited.has(id):
				t.rooms.found += 1
		var boss := str(world.get_room_value(id, "boss", "")).strip_edges()
		if not boss.is_empty():
			for t: Dictionary in parts:
				t.bosses.total += 1
				if bosses.has(boss.to_lower()):
					t.bosses.found += 1
		var entries: Array = lists[id] if lists.has(id) else of_room(world, id)
		for e: Dictionary in entries:
			var kind := str(e.get("kind", ""))
			var key := "items" if kind in ITEM_KINDS else ("secrets" if kind == "secret" else ("currency" if kind == "currency" else ""))
			if key.is_empty():
				continue
			var got := found.has(str(e.get("id", "")))
			for t: Dictionary in parts:
				t[key].total += 1
				if got:
					t[key].found += 1
	all.by_area = by_area
	return all

static func _blank() -> Dictionary:
	return {"items": {"total": 0, "found": 0}, "secrets": {"total": 0, "found": 0}, "currency": {"total": 0, "found": 0},
		"bosses": {"total": 0, "found": 0}, "rooms": {"total": 0, "found": 0}}

## The world setting "completion": which totals count toward the percentage and how much
## (default items and bosses, equally).
static func weights(world: MDSWorld) -> Dictionary:
	var w: Variant = world.get_setting(SETTING, {}) if world else {}
	var out := {"items": 1.0, "bosses": 1.0, "rooms": 0.0, "secrets": 0.0}
	if w is Dictionary:
		for k in out:
			if (w as Dictionary).has(k):
				out[k] = maxf(0.0, float(w[k]))
	return out

## The completion percentage (0..100) of [param t] (a part of [method totals]) with [param w]
## ([method weights]): each counted total adds found / total times its weight; totals with
## nothing in them don't count. 100 when nothing counts.
static func percent(t: Dictionary, w: Dictionary) -> float:
	var sum := 0.0
	var weight := 0.0
	for k: String in w:
		var part: Dictionary = t.get(k, {})
		if float(w[k]) <= 0.0 or int(part.get("total", 0)) <= 0:
			continue
		sum += float(w[k]) * float(part.found) / float(part.total)
		weight += float(w[k])
	return 100.0 if weight <= 0.0 else 100.0 * sum / weight

static func _local_position(node: Node, root: Node) -> Vector2:
	var xform := Transform2D.IDENTITY
	var n := node
	while n and n != root:
		if n is Node2D:
			xform = (n as Node2D).transform * xform
		n = n.get_parent()
	return xform.origin
