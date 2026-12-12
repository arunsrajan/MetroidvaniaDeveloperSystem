extends RefCounted
## A small world with things to find, for the collectibles index and completion tests:
##   Woods_01 (area Woods): a red key (Items/RedKey), a pickup that comes back (Loose), a coin
##   Woods_02 (Woods): a health fragment (Heart), a secret wall (SecretWall), a wall that needs
##              the dash (LockedWall, not a secret), the map of the Caves (CavesMap)
##   Caves_01 (Caves, boss "Golem"): the dash (Dash)
## Rooms in a row, joined by gates; start in Woods_01.

const DIR := "res://tests/tmp/collectibles"
const WORLD := DIR + "/collect.mdsworld.json"

static func build() -> MDSWorld:
	DirAccess.make_dir_recursive_absolute(DIR)
	var world := MDSWorld.new()
	world.path = WORLD
	world.data.areas["Woods"] = {"color": "#4a7a3c"}
	world.data.areas["Caves"] = {"color": "#5a5a7a"}
	var w1 := world.add_room("Woods_01", Rect2(0, 0, 1152, 648), 0, "Woods")
	var w2 := world.add_room("Woods_02", Rect2(1152, 0, 1152, 648), 0, "Woods")
	var c1 := world.add_room("Caves_01", Rect2(2304, 0, 1152, 648), 0, "Caves")
	world.get_gates(w1)["right1"] = {"pos": [1152, 520], "side": "right"}
	world.get_gates(w2)["left1"] = {"pos": [0, 520], "side": "left"}
	world.get_gates(w2)["right1"] = {"pos": [1152, 520], "side": "right"}
	world.get_gates(c1)["left1"] = {"pos": [0, 520], "side": "left"}
	world.connect_gates(w1, "right1", w2, "left1")
	world.connect_gates(w2, "right1", c1, "left1")
	world.data.rooms[c1].boss = "Golem"
	world.set_start_room(w1)
	for id in [w1, w2, c1]:
		var path := "%s/%s.tscn" % [DIR, id.to_lower()]
		var root := room(world, id)
		_own(root, root)
		var packed := PackedScene.new()
		packed.pack(root)
		ResourceSaver.save(packed, path)
		root.free()
		world.set_room_scene(id, path)
	world.save()
	MDSWorld._cache.erase(WORLD)
	return world

static func room(world: MDSWorld, id: String) -> Node2D:
	var root := Node2D.new()
	root.name = id.to_pascal_case()
	var floor_body := StaticBody2D.new()
	floor_body.name = "Floor"
	root.add_child(floor_body)
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(1400, 72)
	cs.shape = r
	cs.position = Vector2(576, 612)
	floor_body.add_child(cs)
	var gates := Node2D.new()
	gates.name = "Gates"
	root.add_child(gates)
	for g in world.get_gates(id):
		var gate := MDSWorldSceneTools.new_gate_node(world, id, g)
		gate.position = world.get_gate_local_pos(id, g)
		gates.add_child(gate)
	match id:
		"Woods_01":
			var items := Node2D.new()
			items.name = "Items"
			items.position = Vector2(100, 0)
			root.add_child(items)
			var key := MDSPickup.new()
			key.name = "RedKey"
			var data := MDSItemData.new()
			data.id = "red_key"
			data.display_name = "Red Key"
			key.item = data
			key.position = Vector2(300, 300)
			items.add_child(key)
			var loose := MDSPickup.new()
			loose.name = "Loose"
			loose.persistent = false
			loose.position = Vector2(800, 500)
			root.add_child(loose)
			var coin := MDSCurrencyPickup.new()
			coin.name = "Coin"
			coin.position = Vector2(900, 500)
			root.add_child(coin)
		"Woods_02":
			var heart := MDSHealthUpgrade.new()
			heart.name = "Heart"
			heart.position = Vector2(200, 200)
			root.add_child(heart)
			var secret := MDSBreakable.new()
			secret.name = "SecretWall"
			secret.position = Vector2(600, 500)
			root.add_child(secret)
			var locked := MDSBreakable.new()
			locked.name = "LockedWall"
			locked.requires = PackedStringArray(["dash"])
			locked.position = Vector2(700, 500)
			root.add_child(locked)
			var map := MDSMapPickup.new()
			map.name = "CavesMap"
			map.area = "Caves"
			map.position = Vector2(900, 540)
			root.add_child(map)
		"Caves_01":
			var dash := MDSAbilityPickup.new()
			dash.name = "Dash"
			var ab := MDSAbilityData.new()
			ab.id = "dash"
			dash.ability = ab
			dash.position = Vector2(600, 540)
			root.add_child(dash)
	return root

static func _own(n: Node, root: Node) -> void:
	for c in n.get_children():
		c.owner = root
		_own(c, root)
