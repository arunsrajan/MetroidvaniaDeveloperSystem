@tool
class_name MDSSoundTools
extends RefCounted
## The editor's side of the game's sound effects ([MDSSoundBank], [MDSSfx]): making the project's
## bank and setting it in Project Settings, listing and changing its events (the Scenes menu and
## the MCP tools use these), and the Issues tab's note on events that have no sound yet.

const SETTING := MDSGameplaySetup.PREFIX + "audio/sound_bank"
const DEFAULT_PATH := "res://sound_bank.tres"

## The bank set in Project Settings ("" when none).
static func bank_path() -> String:
	return str(ProjectSettings.get_setting(SETTING, ""))

## Makes the project's sound bank at [param path] (empty: the one in Project Settings, else
## [constant DEFAULT_PATH]) with every default event, or adds the default events an existing one
## lacks, and sets it as the game's bank. Returns {ok, path, created, added, error}.
static func ensure_bank(path := "") -> Dictionary:
	if path.is_empty():
		path = bank_path()
	if path.is_empty():
		path = DEFAULT_PATH
	if not path.begins_with("res://") or not (path.ends_with(".tres") or path.ends_with(".res")):
		return {"ok": false, "error": "The bank must be a .tres or .res file under res://", "path": path}
	var created := false
	var bank: MDSSoundBank
	if ResourceLoader.exists(path):
		bank = load(path) as MDSSoundBank
		if not bank:
			return {"ok": false, "error": "%s is not a sound bank" % path, "path": path}
	else:
		bank = MDSSoundBank.new()
		created = true
	var added := bank.add_missing_defaults()
	if created or added > 0:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var err := ResourceSaver.save(bank, path)
		if err != OK:
			return {"ok": false, "error": "Could not save %s (%s)" % [path, error_string(err)], "path": path}
		bank.take_over_path(path)
	if bank_path() != path:
		ProjectSettings.set_setting(SETTING, path)
		if Engine.is_editor_hint():
			ProjectSettings.save()
	return {"ok": true, "path": path, "created": created, "added": added}

## Every event of the bank at [param path] (empty: the project's): name -> {streams, silent,
## volume_db, pitch_min, pitch_max, bus, positional, cooldown, max_voices, default}.
static func describe(path := "") -> Dictionary:
	var bank := _load(path)
	if not bank:
		return {}
	var out := {}
	for n: StringName in bank.events:
		var e: MDSSoundEvent = bank.events[n]
		if not e:
			continue
		var streams := PackedStringArray()
		for s in e.streams:
			if s:
				streams.append(s.resource_path)
		out[str(n)] = {"streams": streams, "silent": e.is_silent(), "volume_db": e.volume_db, "pitch_min": e.pitch_min,
			"pitch_max": e.pitch_max, "bus": str(e.bus), "positional": e.positional, "cooldown": e.cooldown,
			"max_voices": e.max_voices, "chance": e.chance, "along": str(e.along), "default": MDSSoundBank.DEFAULT_EVENTS.has(n),
			"about": str(MDSSoundBank.DEFAULT_EVENTS.get(n, ""))}
	return out

## Sets event [param event_name] of the bank at [param path] (empty: the project's), making it
## when the bank lacks it: [param streams] (paths of audio files; null keeps them) and any of
## [param props] (volume_db, pitch_min, pitch_max, bus, positional, max_distance, cooldown,
## max_voices, chance, along). Returns {ok, event, error}.
static func set_event(event_name: String, streams: Variant = null, props := {}, path := "") -> Dictionary:
	if event_name.strip_edges().is_empty():
		return {"ok": false, "error": "An event needs a name"}
	if path.is_empty():
		var made := ensure_bank()
		if not made.ok:
			return made
		path = made.path
	var bank := _load(path)
	if not bank:
		return {"ok": false, "error": "No sound bank at %s" % path}
	var key := StringName(event_name.strip_edges())
	var e: MDSSoundEvent = bank.get_event(key)
	if not e:
		e = MDSSoundBank.default_event(key)
	if streams != null:
		var list: Array[AudioStream] = []
		for p in (streams as Array):
			var sp := str(p)
			var s := load(sp) as AudioStream if ResourceLoader.exists(sp) else null
			if not s:
				return {"ok": false, "error": "%s is not an audio file in the project" % sp}
			list.append(s)
		e.streams = list
	for k: String in props:
		if not k in ["volume_db", "pitch_min", "pitch_max", "bus", "positional", "max_distance", "cooldown", "max_voices", "chance", "along"]:
			return {"ok": false, "error": "Unknown event setting '%s'" % k}
		e.set(k, StringName(str(props[k])) if k in ["bus", "along"] else props[k])
	var events := bank.events.duplicate()
	events[key] = e
	bank.events = events
	var err := ResourceSaver.save(bank, path)
	if err != OK:
		return {"ok": false, "error": "Could not save %s (%s)" % [path, error_string(err)]}
	return {"ok": true, "path": path, "event": describe(path).get(str(key), {})}

## The Issues tab's notes on the project's bank: a bank that is set but missing, and default
## events that have no sound yet. Each {severity, message} ([enum MDSValidator.Severity]).
static func issues() -> Array:
	var path := bank_path()
	if path.is_empty():
		return []
	if not ResourceLoader.exists(path) or not load(path) is MDSSoundBank:
		return [{"severity": MDSValidator.Severity.WARNING, "message": "The sound bank in Project Settings (%s) is missing or is not a sound bank; the game plays no sound effects" % path}]
	var bank := load(path) as MDSSoundBank
	var silent := PackedStringArray()
	for n: StringName in MDSSoundBank.DEFAULT_EVENTS:
		var e := bank.get_event(n)
		if not e or e.is_silent():
			silent.append(str(n))
	if silent.is_empty():
		return []
	var shown := ", ".join(silent.slice(0, 6)) + (", ..." if silent.size() > 6 else "")
	return [{"severity": MDSValidator.Severity.INFO, "message": "Sound bank: %d of %d events have no sound yet (%s). Give them streams in %s" % [silent.size(), MDSSoundBank.DEFAULT_EVENTS.size(), shown, path.get_file()]}]

static func _load(path: String) -> MDSSoundBank:
	if path.is_empty():
		path = bank_path()
	return load(path) as MDSSoundBank if not path.is_empty() and ResourceLoader.exists(path) else null
