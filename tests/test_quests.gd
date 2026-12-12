extends "res://tests/test_case.gd"
## Quests: MDSQuestData and MDSQuestStep, the kit starting them (by code, by a condition, by a
## dialogue line), moving through steps as items, bosses and code complete them, giving rewards,
## putting a map marker at each step's room, the quest log, saving and loading (and migrating a
## version 1 save), the "quest:<id>" condition, the banner, and the editor's analysis and Issues.

const Fixture := preload("res://tests/game_fixture.gd")

var game: MDSWorldGame
var kit: MDSGameplay

func _run() -> void:
	MDSGameplaySetup.ensure_runtime_actions()
	_resources()
	_analysis()
	Fixture.build()
	game = Fixture.make_game()
	kit = MDSGameplay.new()
	kit.name = "Gameplay"
	game.add_child(kit)
	var box := MDSDialogueBox.new()
	box.name = "DialogueBox"
	game.add_child(box)
	add_child(game)
	await game.room_loaded
	await physics_frames(3)
	await _kit()
	_save_load()
	await _dialogue(box)
	game.queue_free()
	await get_tree().process_frame
	get_tree().paused = false

func _lantern() -> MDSQuestData:
	var q := MDSQuestData.make("Lost Lantern", "The lost lantern", [
		["Find two herbs", "item:herb>=2", "Garden_02"],
		["Defeat the Warden", "boss:Warden", "Crypt_01"],
		["Tell the keeper", "", ""],
	])
	q.description = "The keeper lost her lantern."
	q.reward_items = {"potion": 2}
	q.reward_currency = 50
	q.reward_flags = PackedStringArray(["helped_keeper", "!wanted"])
	return q

func _resources() -> void:
	var q := _lantern()
	check(q.get_id() == "lost_lantern" and q.steps.size() == 3 and q.steps[1].done_when == "boss:Warden" and q.steps[0].marker_room == "Garden_02", "make builds a quest with its steps")
	check(q.problems().is_empty(), "a whole quest has no problems (%s)" % [q.problems()])
	var bare := MDSQuestData.new()
	check(not bare.problems().is_empty(), "a quest with no steps has a problem")
	check(MDSAnnotations.parse_condition("quest:lost_lantern") == ["quest", "lost_lantern"], "quest:<id> is a condition")
	check(MDSAnalysis.grant_key("quest:Lost Lantern") == "quest:lost_lantern", "matched to the quest's id")
	var found := {}
	MDSGameTextTools._resource(q, "lantern.tres", found, {})
	check(found.has("The lost lantern") and found.has("Find two herbs") and found.has("The keeper lost her lantern."), "its title, description and steps are game text to translate (%s)" % [found.keys()])
	# The editor finds the project's quests by their files.
	var dir := TMP + "/quests_found"
	DirAccess.make_dir_recursive_absolute(dir)
	check(ResourceSaver.save(q, dir + "/lantern.tres") == OK, "a quest saved as a file")
	check(dir + "/lantern.tres" in MDSQuestData.find_paths(dir), "find_paths finds it")
	DirAccess.remove_absolute(dir + "/lantern.tres")
	DirAccess.remove_absolute(dir)

## R0 -> R1 (needs quest:lost_lantern) -> R2. R0 has the herbs, R1 the Warden.
func _world() -> MDSWorld:
	var w := MDSWorld.new()
	var ids: Array[String] = []
	for i in 3:
		ids.append(w.add_room("R%d" % i, Rect2(i * 1152, 0, 1152, 648), 0))
	for i in 2:
		w.get_gates(ids[i])["right1"] = {"pos": [1152, 500], "side": "right"}
		w.get_gates(ids[i + 1])["left1"] = {"pos": [0, 500], "side": "left"}
		w.connect_gates(ids[i], "right1", ids[i + 1], "left1")
	w.set_start_room(ids[0])
	w.set_room_value("R0", "grants", ["item:herb", "item:herb"])
	return w

func _analysis() -> void:
	var w := _world()
	w.get_gate("R1", "right1").requires = ["quest:lost_lantern"]
	w.get_gate("R2", "left1").requires = ["quest:lost_lantern"]
	var q := MDSQuestData.make("lost_lantern", "The lost lantern", [["Find a herb", "item:herb", "R0"], ["Done", "", "R1"]])
	var a := MDSAnalysis.new(MDSGraph.from_world(w, {}), w, {})
	a.quests = [q]
	a.run()
	check(a.sphere_of.get("R2", -1) == 1, "a door that needs a quest opens once its steps can be done (%s)" % [a.sphere_of])
	var steps := a.get_quest_steps()
	check(steps.size() == 2 and steps[0].sphere == 0 and str(steps[0].problem).is_empty(), "the quest's steps are listed with their sphere (%s)" % [steps])
	var issues := MDSWorldValidator.run(w, a, {})
	var msgs: Array = issues.map(func(i: Dictionary) -> String: return str(i.message))
	check(not msgs.any(func(m: String) -> bool: return m.contains("quest:lost_lantern") or m.begins_with("Quest ")), "no issue for a quest that can be finished (%s)" % [msgs])
	check(not msgs.any(func(m: String) -> bool: return m.contains("'item:herb' is granted but no door requires it")), "an item a quest needs is not called useless")
	# A step that waits for something no room grants, a marker room that doesn't exist, and a
	# door needing a quest that doesn't exist.
	var stuck := MDSQuestData.make("stuck", "Stuck", [["Ring the bell", "flag:bell_rung", "R0"], ["Go home", "", "Nowhere"]])
	w.get_gate("R0", "right1").requires = ["quest:ghost"]
	w.get_gate("R1", "left1").requires = ["quest:ghost"]
	var b := MDSAnalysis.new(MDSGraph.from_world(w, {}), w, {})
	b.quests = [q, stuck]
	b.run()
	var bs := b.get_quest_steps()
	check(bs[2].sphere == -1 and "bell_rung" in str(bs[2].problem), "a step whose condition is never met can never complete (%s)" % [bs[2]])
	check("step 1 before" in str(bs[3].problem) and "Nowhere" in str(bs[3].problem), "the step after it can't either, and a missing marker room is named (%s)" % [bs[3].problem])
	msgs = MDSWorldValidator.run(w, b, {}).map(func(i: Dictionary) -> String: return str(i.message))
	check(msgs.any(func(m: String) -> bool: return m.begins_with("Quest Stuck step 1")), "Issues says the quest step can never complete (%s)" % [msgs])
	check(msgs.any(func(m: String) -> bool: return m.contains("no quest 'ghost' exists")), "and that a door needs a quest that doesn't exist")
	check(b.locked.has("R1"), "the door behind a quest that doesn't exist stays shut")
	# An area objective can be a quest.
	w.get_gate("R0", "right1").requires = []
	w.get_gate("R1", "left1").requires = []
	w.add_area("Fields")
	w.data.areas["Fields"]["objective"] = "Help the keeper"
	w.data.areas["Fields"]["objective_done_when"] = "quest:lost_lantern"
	var c := MDSAnalysis.new(MDSGraph.from_world(w, {}), w, {})
	c.quests = [q]
	c.run()
	var obj: Array = c.get_objectives().filter(func(o: Dictionary) -> bool: return o.area == "Fields")
	check(obj.size() == 1 and obj[0].kind == "quest" and str(obj[0].problem).is_empty() and obj[0].sphere == 0, "an objective done by a quest can complete (%s)" % [obj])
	var c2 := MDSAnalysis.new(MDSGraph.from_world(w, {}), w, {})
	c2.quests = [stuck]
	c2.run()
	obj = c2.get_objectives().filter(func(o: Dictionary) -> bool: return o.area == "Fields")
	check(obj.size() == 1 and "no quest" in str(obj[0].problem), "one done by a quest that doesn't exist can't (%s)" % [obj])

func _kit() -> void:
	var events: Array = []
	kit.quest_started.connect(func(id: String) -> void: events.append("start " + id))
	kit.quest_step_completed.connect(func(id: String, s: int) -> void: events.append("step %s %d" % [id, s]))
	kit.quest_completed.connect(func(id: String) -> void: events.append("done " + id))
	var banner := game.find_child("Banner", true, false) as MDSObjectiveBanner
	kit.set_flag("wanted")
	var gold := kit.currency
	check(kit.start_quest(_lantern()), "start_quest starts a quest it didn't know")
	check(not kit.start_quest("lost_lantern"), "and not twice")
	check(kit.is_quest_started("lost_lantern") and kit.get_quest_step("lost_lantern") == 0 and events == ["start lost_lantern"], "it is on its first step (%s)" % [events])
	check(game.map_pins.has("quest_lost_lantern") and _pin_room("quest_lost_lantern") == "Garden_02", "a quest marker is at the first step's room (%s)" % [game.map_pins.get("quest_lost_lantern")])
	check(banner and banner.shown_heading == "Quest" and banner.shown_text == "Find two herbs", "the banner shows the step to do (%s: %s)" % [banner.shown_heading if banner else "", banner.shown_text if banner else ""])
	kit.add_item("herb")
	check(kit.get_quest_step("lost_lantern") == 0, "one herb isn't enough")
	kit.add_item("herb")
	check(kit.get_quest_step("lost_lantern") == 1 and "step lost_lantern 0" in events, "the second herb completes the first step")
	check(_pin_room("quest_lost_lantern") == "Crypt_01", "the marker moves to the next step's room")
	check(banner.shown_text == "Defeat the Warden", "the banner shows the next step")
	game.defeat_boss("Warden")
	check(kit.get_quest_step("lost_lantern") == 2, "defeating the boss completes the second step")
	check(not game.map_pins.has("quest_lost_lantern"), "a step with no room has no marker")
	check(not kit.is_condition_met("quest", "lost_lantern"), "quest:lost_lantern isn't met yet")
	check(kit.complete_quest_step("lost_lantern"), "complete_quest_step does a step that code completes")
	check(kit.is_quest_done("lost_lantern") and events[-1] == "done lost_lantern", "the last step finishes it (%s)" % [events])
	check(kit.get_item_count("potion") == 2 and kit.currency == gold + 50 and MDSGameplay.truthy(kit.get_flag("helped_keeper")) and not MDSGameplay.truthy(kit.get_flag("wanted")), "its rewards are given: items, money, a flag set and one cleared")
	check(kit.are_met(PackedStringArray(["quest:lost_lantern"])) and game.is_condition_met("quest:lost_lantern"), "quest:lost_lantern is met")
	check(banner.shown_heading == "Quest complete", "the banner says it is done")
	check(not kit.complete_quest_step("lost_lantern"), "nothing more to complete")
	# A quest that starts by itself once a condition is met, one not hidden that shows before it
	# starts, and a hidden one that doesn't.
	var follow := MDSQuestData.make("thanks", "A thank-you", [["Visit the keeper", "flag:visited", ""]])
	follow.start_when = "flag:helped_keeper"
	kit.register_quest(follow)
	var open := MDSQuestData.make("open", "Open quest", [["Do it", "", ""]])
	open.hidden = false
	kit.register_quest(open)
	kit.register_quest(MDSQuestData.make("secret", "Secret quest", [["Hush", "", ""]]))
	kit.check_quests()
	check(kit.is_quest_started("thanks") and not kit.is_quest_started("open"), "a quest starts by itself once its start_when is met")
	var log := kit.get_quest_log()
	var ids: Array = log.map(func(e: Dictionary) -> String: return str(e.id))
	check(ids == ["thanks", "lost_lantern", "open"], "the quest log lists quests being done first, then done and not started ones, but not hidden ones (%s)" % [ids])
	check(log[1].steps.size() == 3 and log[1].steps.all(func(s: Dictionary) -> bool: return s.done) and log[0].steps.size() == 1 and not log[0].steps[0].done, "with their steps so far (%s)" % [log])
	var text := MDSPauseMenu.quest_text(log[1])
	check(text.begins_with("The keeper lost her lantern.") and "✓ Find two herbs" in text, "the Journal shows its description and ticked steps (%s)" % text)
	kit.set_flag("visited")
	check(kit.is_quest_done("thanks"), "setting the flag a step waits for completes it")

func _pin_room(id: String) -> String:
	var pin: Dictionary = game.map_pins.get(id, {})
	if pin.is_empty():
		return ""
	var at: Array = pin.get("position", [0, 0])
	return game.world.room_at(Vector2(at[0], at[1]), int(pin.get("layer", 0)))

func _save_load() -> void:
	var data := kit.mds_get_save_data()
	check(data.version == 2 and (data.quests as Dictionary).has("lost_lantern"), "quests are saved")
	kit.mds_set_save_data({})
	check(kit.quests.is_empty() and not kit.is_quest_done("lost_lantern"), "a new game has none")
	kit.mds_set_save_data(data)
	check(kit.is_quest_done("lost_lantern") and kit.is_quest_done("thanks") and not kit.is_quest_started("open"), "loading brings them back")
	var old := {"version": 1, "items": {"herb": 1}}
	var migrated := kit.migrate(old)
	check(migrated.version == 2 and migrated.quests == {}, "a version 1 save gains an empty quest list")
	kit.mds_set_save_data(old)
	check(kit.get_item_count("herb") == 1 and kit.quests.is_empty(), "and loads")

func _dialogue(box: MDSDialogueBox) -> void:
	var q := MDSQuestData.make("bridge", "The broken bridge", [["Find planks", "item:plank", "Garden_01"]])
	var d := MDSDialogueData.new()
	var l := MDSDialogueLine.new()
	l.text = "Could you fix the bridge?"
	l.start_quest = q
	d.lines = [l]
	box.start(d)
	await physics_frames(2)
	check(kit.is_quest_started("bridge") and kit.get_quest_data("bridge") == q, "a dialogue line starts its quest when shown")
	check(_pin_room("quest_bridge") == "Garden_01", "with its marker")
	box.end()
	await physics_frames(2)
	var l2 := MDSDialogueLine.new()
	l2.set_flag = "asked"
	l2.start_quest = MDSQuestData.make("other", "Other", [["x", "", ""]])
	l2.apply(kit)
	check(MDSGameplay.truthy(kit.get_flag("asked")) and kit.is_quest_started("other"), "apply sets the line's flag and starts its quest")
