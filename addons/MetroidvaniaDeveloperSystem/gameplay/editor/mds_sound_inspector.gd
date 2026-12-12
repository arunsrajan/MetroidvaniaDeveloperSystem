@tool
class_name MDSSoundInspectorPlugin
extends EditorInspectorPlugin
## Inspector plugin for [MDSSoundEvent]: a "Play" button at the top that plays the event as the
## game would (a stream picked at random, at its volume, with a pitch from its range), to hear it
## without running the game.

static var _player: AudioStreamPlayer
static var _last := -1

func _can_handle(object: Object) -> bool:
	return object is MDSSoundEvent

func _parse_begin(object: Object) -> void:
	var event := object as MDSSoundEvent
	var button := MDSUi.button("Play", "Hear this sound as the game plays it: a stream picked at random, at its volume, with a pitch from its range")
	MDSL10n.apply(button)
	button.pressed.connect(func() -> void: preview(event))
	add_custom_control(button)

## Plays [param event] once in the editor (stops the last preview). Returns whether it had a sound.
static func preview(event: MDSSoundEvent) -> bool:
	if not event or event.is_silent():
		return false
	if not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.name = "MDSSoundPreview"
		if Engine.is_editor_hint():
			EditorInterface.get_base_control().add_child(_player)
		else:
			(Engine.get_main_loop() as SceneTree).root.add_child(_player)
	_last = event.pick(_last)
	_player.stop()
	_player.stream = event.streams[_last]
	_player.volume_db = event.volume_db
	_player.pitch_scale = event.pick_pitch()
	_player.bus = MDSSfx.bus_or_master(event.bus)
	_player.play()
	return true

static func free_player() -> void:
	if is_instance_valid(_player):
		_player.queue_free()
	_player = null
