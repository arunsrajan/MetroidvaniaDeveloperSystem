extends Node
## The MDS25D autoload (added when the MDS 2.5D add-on is enabled): gives an [MDSWorldGame] an
## [MDS25DView] when its world has the 2.5D view turned on (world setting [code]view_25d[/code]) and
## the game scene has no view of its own.

func _ready() -> void:
	MDS25DWind.ensure_globals()
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is MDSWorldGame:
		_check.call_deferred(n)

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
