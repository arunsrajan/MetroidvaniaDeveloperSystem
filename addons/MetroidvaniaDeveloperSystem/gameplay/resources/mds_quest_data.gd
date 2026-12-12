@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_quest.svg")
class_name MDSQuestData
extends Resource
## A quest: a title, a description and steps done one after another ([MDSQuestStep]), with
## rewards when the last is done. [MDSGameplay] keeps where each quest stands and saves it.
##
## It starts with [method MDSGameplay.start_quest], a dialogue line's
## [member MDSDialogueLine.start_quest], or by itself once [member start_when] is met. A
## [member hidden] quest stays out of the quest log until it starts; others show as "not started"
## once known (in [member MDSGameplay.quests_database]).

@export var id := ""
@export var title := ""
@export_multiline var description := ""
@export var steps: Array[MDSQuestStep] = []
## Starts by itself once this MDS condition string is met (empty: something must start it).
@export var start_when := ""
## Out of the quest log until it starts.
@export var hidden := true
## Item id -> how many, given when it is done.
@export var reward_items: Dictionary = {}
## Flags set when it is done (a [code]!flag[/code] clears one).
@export var reward_flags: PackedStringArray = []
@export var reward_currency := 0

## Its id as the kit stores it (else its file's name).
func get_id() -> String:
	var i := id if not id.is_empty() else resource_path.get_file().get_basename()
	return MDSGameplay.normalize_id(i)

## Its title as the player reads it, in their language.
func get_display_name() -> String:
	return MDSGameText.t(title) if not title.is_empty() else get_id().capitalize()

## A quest of [param p_id] with steps of [param texts] and their conditions (for code and tests).
static func make(p_id: String, p_title: String, step_specs: Array) -> MDSQuestData:
	var q := MDSQuestData.new()
	q.id = p_id
	q.title = p_title
	for spec: Variant in step_specs:
		if spec is Array:
			q.steps.append(MDSQuestStep.make(str(spec[0]), str(spec[1]) if spec.size() > 1 else "", str(spec[2]) if spec.size() > 2 else ""))
		else:
			q.steps.append(MDSQuestStep.make(str(spec)))
	return q

## The quest files under [param root] ([code].tres[/code] whose class is MDSQuestData), the plugin
## and hidden folders left out. For the editor's checks.
static func find_paths(root := "res://") -> PackedStringArray:
	var out := PackedStringArray()
	_scan(root, out, 0)
	return out

static func _scan(dir: String, out: PackedStringArray, depth: int) -> void:
	if depth > 12 or dir.begins_with("res://addons") or dir.begins_with("res://.godot"):
		return
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension() == "tres":
			var path := dir.path_join(f)
			var file := FileAccess.open(path, FileAccess.READ)
			if file and file.get_line().contains("script_class=\"MDSQuestData\""):
				out.append(path)
	for sub in d.get_directories():
		if not sub.begins_with("."):
			_scan(dir.path_join(sub), out, depth + 1)

## What is wrong with it, one line each (empty: nothing).
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if steps.is_empty():
		out.append("it has no steps")
	for i in steps.size():
		if steps[i] == null or steps[i].text.strip_edges().is_empty():
			out.append("step %d has no text" % (i + 1))
	return out
