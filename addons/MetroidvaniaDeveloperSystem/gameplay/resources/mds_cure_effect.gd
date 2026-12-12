@tool
@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_cure_effect.svg")
class_name MDSCureEffect
extends MDSItemEffect
## Clears statuses ([MDSStatusEffect]) from the one using the item: those of [member ids], or all
## of them when it is empty ([method MDSHealth.clear_statuses]). An antidote clears poison.

## The status ids it clears (empty: every one).
@export var ids: PackedStringArray = []

func apply(target: Node) -> bool:
	var h := MDSHealth.of(target)
	if not h:
		return false
	if ids.is_empty():
		return h.clear_statuses() > 0
	var cleared := 0
	for id in ids:
		cleared += 1 if h.remove_status(id) else 0
	return cleared > 0
