@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_cutscene.svg")
class_name MDSCutsceneStep
extends Resource
## One step of a cutscene ([MDSCutscene]), played by [MDSCutscenePlayer]. [member kind] says what
## it does; the inspector shows only the fields that kind uses.
##
## Node fields ([member target], [member speaker], [member to_node]) are paths from the room (the
## scene the cutscene plays in); an empty [member target] means the player. With
## [member wait] off the next step starts at once while this one goes on (moves, camera, fades
## and dialogue side by side). A step with a [member label] can be jumped to by a BRANCH.

enum Kind {
	LOCK_PLAYER, ## Holds the player still (input off, gravity on).
	UNLOCK_PLAYER, ## Gives the player back.
	CAMERA_FOCUS, ## Holds the camera on [member target] at [member zoom].
	CAMERA_FRAME, ## Shows all of [member area] (room coordinates).
	CAMERA_RELEASE, ## Gives the camera back to the room.
	MOVE_ACTOR, ## Moves [member target] to [member to_node] (else [member to]) at [member speed].
	DIALOGUE, ## Plays [member dialogue] in the dialogue box, [member speaker] talking.
	WAIT, ## Waits [member seconds].
	SET_FLAG, ## Sets [member flag] (a [code]!flag[/code] clears it).
	BRANCH, ## Jumps to the step labelled [member goto] while [member condition] is met.
	ANIMATION, ## Plays [member animation] on [member target] (an AnimationPlayer, a sprite, a character).
	SOUND, ## Plays sound event [member sound_event] at [member target].
	MUSIC, ## Changes the music to [member music] (empty: back to the area's).
	FADE, ## Fades the screen to [member fade_alpha] of [member fade_color] over [member seconds].
	VIDEO, ## Plays [member video] over the whole screen, [member pause_game] holding the game still.
	ROOM, ## Moves the player to [member room]: into [member gate], or standing at [member to].
	ABILITY, ## Gives the player [member ability], as an [MDSAbilityPickup] does.
}

@export var kind: Kind = Kind.WAIT:
	set(v):
		kind = v
		notify_property_list_changed()
## A name a BRANCH can jump to (empty: none).
@export var label := ""
## Whether the cutscene waits for this step to end before the next one.
@export var wait := true
@export var target: NodePath
## How long: a WAIT, a FADE, a camera hold (0: until CAMERA_RELEASE or the end), a move (0: from
## [member speed]).
@export var seconds := 1.0
@export var zoom := 1.5
@export var area := Rect2(0, 0, 640, 360)
@export var to: Vector2
@export var to_node: NodePath
## px/s (0: the player's run speed, or 160 for other actors).
@export var speed := 0.0
@export var dialogue: MDSDialogueData
@export var speaker: NodePath
@export var flag := ""
## An MDS condition string.
@export var condition := ""
@export var goto := ""
@export var animation: StringName
@export var sound_event: StringName
@export var music: AudioStream
@export var fade_color := Color.BLACK
@export_range(0.0, 1.0) var fade_alpha := 1.0
## The film: an Ogg Theora file (.ogv), the format Godot plays. It keeps its shape, with black bars.
@export var video: VideoStream
## How loud the video's own sound is (dB).
@export_range(-60.0, 12.0, 0.5) var video_volume_db := 0.0
## Holds the game, its sounds and its music still while the video plays.
@export var pause_game := true
## The room's name in the world. The cutscene goes on there: node paths of later steps start from it.
@export var room := ""
## The gate of [member room] to come in by (empty: at [member to]).
@export var gate := ""

## The ability to give (gameplay/data/*.tres, or your own).
@export var ability: MDSAbilityData

const _FIELDS := {
	Kind.LOCK_PLAYER: [],
	Kind.UNLOCK_PLAYER: [],
	Kind.CAMERA_FOCUS: ["target", "zoom", "seconds"],
	Kind.CAMERA_FRAME: ["area", "seconds"],
	Kind.CAMERA_RELEASE: [],
	Kind.MOVE_ACTOR: ["target", "to", "to_node", "speed", "seconds"],
	Kind.DIALOGUE: ["dialogue", "speaker"],
	Kind.WAIT: ["seconds"],
	Kind.SET_FLAG: ["flag"],
	Kind.BRANCH: ["condition", "goto"],
	Kind.ANIMATION: ["target", "animation"],
	Kind.SOUND: ["target", "sound_event"],
	Kind.MUSIC: ["music"],
	Kind.FADE: ["fade_color", "fade_alpha", "seconds"],
	Kind.VIDEO: ["video", "video_volume_db", "pause_game"],
	Kind.ROOM: ["room", "gate", "to"],
	Kind.ABILITY: ["ability"],
}
const _ALWAYS := ["kind", "label", "wait"]

## The fields [param k] uses (besides kind, label and wait).
static func fields_of(k: Kind) -> Array:
	return _FIELDS.get(k, [])

func _validate_property(property: Dictionary) -> void:
	var n := str(property.name)
	if n in _ALWAYS or not _is_field(n):
		return
	if not n in fields_of(kind):
		property.usage = PROPERTY_USAGE_NO_EDITOR

func _is_field(n: String) -> bool:
	for list: Array in _FIELDS.values():
		if n in list:
			return true
	return false

## A step of [param k] with [param values] ({field: value}), for code, tests and the MCP tool.
static func make(k: Kind, values := {}) -> MDSCutsceneStep:
	var s := MDSCutsceneStep.new()
	s.kind = k
	for key: String in values:
		if key in s:
			s.set(key, values[key])
	return s

## One line on what it does, for the inspector, logs and the room check.
func describe() -> String:
	var t := String(target) if not target.is_empty() else "player"
	match kind:
		Kind.LOCK_PLAYER: return "Lock the player"
		Kind.UNLOCK_PLAYER: return "Unlock the player"
		Kind.CAMERA_FOCUS: return "Camera on %s" % t
		Kind.CAMERA_FRAME: return "Camera frames %s" % str(area)
		Kind.CAMERA_RELEASE: return "Camera back to the room"
		Kind.MOVE_ACTOR: return "Move %s to %s" % [t, String(to_node) if not to_node.is_empty() else str(to)]
		Kind.DIALOGUE: return "Dialogue %s" % (dialogue.id if dialogue else "(none)")
		Kind.WAIT: return "Wait %ss" % seconds
		Kind.SET_FLAG: return "Set flag %s" % flag
		Kind.BRANCH: return "If %s go to %s" % [condition, goto]
		Kind.ANIMATION: return "Animation %s on %s" % [animation, t]
		Kind.SOUND: return "Sound %s" % sound_event
		Kind.MUSIC: return "Music %s" % (music.resource_path.get_file() if music else "(area)")
		Kind.FADE: return "Fade to %s" % fade_alpha
		Kind.VIDEO: return "Video %s" % (video.resource_path.get_file() if video else "(none)")
		Kind.ROOM: return "To room %s" % room
		Kind.ABILITY: return "Give %s" % (ability.id if ability else "(no ability)")
	return ""
