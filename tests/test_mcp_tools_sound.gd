extends "res://tests/mcp_test_case.gd"
## The sound effects' MCP tools: mds_catalog sound_events lists the project's bank,
## mds_gameplay_setup with sound_bank makes it (the full tier only, as it changes Project Settings),
## mds_sound_event_set gives an event its sounds and settings.

const ONLY_SOUNDS := {"actions": false, "layers": false, "settings": false}

func _run() -> void:
	var before := MDSSoundTools.bank_path()
	var bank := WORK + "/sounds/bank.tres"
	ProjectSettings.set_setting(MDSSoundTools.SETTING, "")
	start_server(MDSMcpGuard.Tier.AUTHOR)
	var none: Dictionary = await ok("mds_catalog", {"kind": "sound_events"})
	check(str(none.bank).is_empty() and none.items.is_empty(), "with no bank, the list says so")
	await refused("mds_gameplay_setup", ONLY_SOUNDS.merged({"sound_bank": bank}), "tier_too_low")
	await refused("mds_sound_event_set", {"event": "player_jump"}, "not_found")
	start_server(MDSMcpGuard.Tier.FULL)
	# After start_server, which empties its folder.
	DirAccess.make_dir_recursive_absolute(WORK + "/sounds")
	var tone := AudioStreamWAV.new()
	var data := PackedByteArray()
	data.resize(800)
	tone.data = data
	ResourceSaver.save(tone, WORK + "/sounds/tone.tres")
	await refused("mds_gameplay_setup", ONLY_SOUNDS.merged({"sound_bank": "res://addons/bank.tres"}), "path_not_allowed")
	await refused("mds_gameplay_setup", ONLY_SOUNDS.merged({"sound_bank": WORK + "/sounds/bank.ogg"}), "bad_arguments")
	var made: Dictionary = (await ok("mds_gameplay_setup", ONLY_SOUNDS.merged({"sound_bank": bank}))).added.sound_bank
	check(made.bank == bank and made.created and int(made.events_added) == MDSSoundBank.DEFAULT_EVENTS.size(), "the full tier makes the bank with every default event")
	check(MDSSoundTools.bank_path() == bank, "and sets it in Project Settings")
	var listed: Dictionary = await ok("mds_catalog", {"kind": "sound_events"})
	var jump: Array = listed.items.filter(func(e: Dictionary) -> bool: return e.id == "player_jump")
	check(listed.bank == bank and listed.items.size() == MDSSoundBank.DEFAULT_EVENTS.size() and jump.size() == 1 and jump[0].silent, "the list has every event, silent")
	var set: Dictionary = await ok("mds_sound_event_set", {"event": "player_jump", "streams": [WORK + "/sounds/tone.tres"], "pitch_min": 0.9, "pitch_max": 1.1, "cooldown": 0.1})
	check(not set.now.silent and set.now.streams.size() == 1 and is_equal_approx(float(set.now.pitch_min), 0.9), "an event gets its sounds and settings")
	var made_new: Dictionary = await ok("mds_sound_event_set", {"event": "lever_creak", "positional": false})
	check(made_new.now.has("silent") and not bool(made_new.now.positional), "a new name adds an event")
	await refused("mds_sound_event_set", {"event": "player_jump", "streams": [WORK + "/sounds/none.ogg"]}, "bad_value")
	await refused("mds_sound_event_set", {"event": "player_jump", "pitch_min": 1.5, "pitch_max": 1.0}, "bad_arguments")
	var again: Dictionary = (await ok("mds_gameplay_setup", ONLY_SOUNDS.merged({"sound_bank": ""}))).added.sound_bank
	check(not again.created and int(again.events_added) == 0, "making it again keeps it")
	check((load(bank) as MDSSoundBank).has_event(&"lever_creak"), "the bank file has the new event")
	end_server()
	ProjectSettings.set_setting(MDSSoundTools.SETTING, before)
