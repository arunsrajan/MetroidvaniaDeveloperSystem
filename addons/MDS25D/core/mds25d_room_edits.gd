@tool
class_name MDS25DRoomEdits
extends Resource
## The changes made by hand to the pieces of one room ([MDS25DPieceEdit]), a file the room names with
## its world value [constant MDS25DView.ROOM_EDITS_KEY]. The 2.5D dock and the
## [code]mds25d_room_pieces[/code] MCP tool write it.

@export var edits: Array[MDS25DPieceEdit] = []

## The change to piece [param id], or null.
func find(id: String) -> MDS25DPieceEdit:
	for e in edits:
		if e and e.id == id:
			return e
	return null

## A copy that shares no change with this one.
func copy() -> MDS25DRoomEdits:
	var out := MDS25DRoomEdits.new()
	for e in edits:
		if e:
			out.edits.append(e.duplicate() as MDS25DPieceEdit)
	return out

## The change to the piece [param made] (one of [member MDS25DPieceBook.pieces]), added when there is none.
func edit_for(made: Dictionary) -> MDS25DPieceEdit:
	var e := find(made.id if not made.get("edit") else (made.edit as MDS25DPieceEdit).id)
	if e:
		return e
	e = MDS25DPieceEdit.new()
	for k: String in ["id", "what", "label", "on", "point", "nth", "place", "depth", "size"]:
		e.set(k, made[k])
	edits.append(e)
	return e
