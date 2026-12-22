@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_cutscene.svg")
class_name MDSCutscene
extends Resource
## A cutscene: its steps in order ([MDSCutsceneStep]), played by [MDSCutscenePlayer] (put one in
## the room, or let an [MDSCutsceneTrigger] start it). The player can skip it while
## [member skippable]: what it leaves behind (flags, where actors stand, the fade, the music)
## stays as if it had played out.

@export var id := ""
@export var steps: Array[MDSCutsceneStep] = []
@export var skippable := true

## The index of the step labelled [param label], or -1.
func find_label(label: String) -> int:
	if label.is_empty():
		return -1
	for i in steps.size():
		if steps[i] and steps[i].label == label:
			return i
	return -1

## What is wrong with it, one line each (empty: nothing). [param root], when given, is the room it
## plays in, to check its node paths.
func problems(root: Node = null) -> PackedStringArray:
	var out := PackedStringArray()
	for i in steps.size():
		var s := steps[i]
		var at := "Step %d: " % (i + 1)
		if s == null:
			out.append(at + "empty")
			continue
		match s.kind:
			MDSCutsceneStep.Kind.DIALOGUE:
				if s.dialogue == null:
					out.append(at + "no dialogue")
			MDSCutsceneStep.Kind.SET_FLAG:
				if s.flag.strip_edges().trim_prefix("!").is_empty():
					out.append(at + "no flag")
			MDSCutsceneStep.Kind.BRANCH:
				if find_label(s.goto) < 0:
					out.append(at + "no step is labelled \"%s\"" % s.goto)
			MDSCutsceneStep.Kind.SOUND:
				if s.sound_event == &"":
					out.append(at + "no sound event")
			MDSCutsceneStep.Kind.ANIMATION:
				if s.animation == &"":
					out.append(at + "no animation")
			MDSCutsceneStep.Kind.VIDEO:
				if s.video == null:
					out.append(at + "no video")
			MDSCutsceneStep.Kind.ABILITY:
				if s.ability == null:
					out.append(at + "no ability")
		if root:
			for f: String in ["target", "speaker", "to_node"]:
				if not f in MDSCutsceneStep.fields_of(s.kind):
					continue
				var p: NodePath = s.get(f)
				if not p.is_empty() and root.get_node_or_null(p) == null:
					out.append(at + "%s %s is not in the room" % [f.replace("_", " "), p])
	return out
