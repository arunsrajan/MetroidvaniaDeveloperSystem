extends Node
## The MDS25D autoload (added when the MDS 2.5D add-on is enabled): gives an [MDSWorldGame] an
## [MDS25DView] when its world has the 2.5D view turned on (world setting [code]view_25d[/code]) and
## the game scene has no view of its own.

## The world setting that gives the scene the project starts with, or F6 runs, a view too (next to
## [code]view_25d[/code], which goes for games started from another scene). The 2.5D dock's
## [b]Play in 3D[/b] sets both.
const FROM_START := "view_25d_from_start"

func _ready() -> void:
	MDS25DWind.ensure_globals()
	get_tree().node_added.connect(_on_node_added)
	# The scene the project starts with is in the tree before any autoload is ready, so it isn't heard
	# of above. Only for worlds that ask for it: those made before have always started flat.
	for n in get_tree().root.get_children():
		if n is MDSWorldGame:
			_check_start.call_deferred(n)

func _on_node_added(n: Node) -> void:
	if n is MDSWorldGame:
		_check.call_deferred(n)

func _check_start(game: MDSWorldGame) -> void:
	if is_instance_valid(game) and game.world and bool(game.world.get_setting(FROM_START, false)):
		_check(game)

func _check(game: MDSWorldGame) -> void:
	if not is_instance_valid(game) or not game.is_inside_tree() or not game.world:
		return
	if not bool(game.world.get_setting(MDS25DView.SETTING, false)):
		return
	if game.find_children("*", "", true, false).any(func(c: Node) -> bool: return c is MDS25DView):
		return
	var v := MDS25DView.new()
	v.name = "View25D"
	v.game = game
	game.add_child(v)
