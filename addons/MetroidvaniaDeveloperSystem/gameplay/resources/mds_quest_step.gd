@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_quest.svg")
class_name MDSQuestStep
extends Resource
## One step of a quest ([MDSQuestData]): what the player is told to do, and when it is done.

## What to do, as the quest log and the banner show it.
@export_multiline var text := ""
## When it is done: an MDS condition string ([code]item:moss_lantern[/code],
## [code]flag:talked_to_elder[/code], [code]boss:Warden[/code], [code]dash[/code]...). Empty:
## only game code completes it ([method MDSGameplay.complete_quest_step]).
@export var done_when := ""
## A room to mark on the map while this is the step to do (empty: none).
@export var marker_room := ""
## The marker's title (empty: the quest's title).
@export var marker_title := ""

## A step of [param p_text], done when [param p_done_when] is met.
static func make(p_text: String, p_done_when := "", p_marker_room := "") -> MDSQuestStep:
	var s := MDSQuestStep.new()
	s.text = p_text
	s.done_when = p_done_when
	s.marker_room = p_marker_room
	return s
