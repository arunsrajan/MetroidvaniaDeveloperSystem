@icon("res://addons/MetroidvaniaDeveloperSystem/icons/gameplay/mds_player_locked_state.svg")
class_name MDSPlayerLockedState
extends MDSPlayerState
## No input. While [MDSWorldGame] changes rooms: no gravity, the velocity left as it is (the game
## gives it back on arrival). While [method MDSPlayer.lock_input] holds it (a cutscene): it slows to
## a stop and falls to the ground. It ends once nothing holds it.

func enter(_previous: StringName, _data: Dictionary) -> void:
	if player.attacks and player.attacks.has_method(&"cancel"):
		player.attacks.call(&"cancel")

func physics_update(delta: float) -> void:
	if player.game and player.game.changing_room:
		return
	if player.is_locked():
		var ground := player.is_on_floor()
		if player.is_walking():
			var dx := player.walk_target - player.global_position.x
			if absf(dx) <= maxf(2.0, player.walk_speed * delta):
				player.global_position.x = player.walk_target
				player.velocity.x = 0.0
				player.walk_target = NAN
				player.walked.emit()
			else:
				player.velocity.x = signf(dx) * player.walk_speed
				player.facing = int(signf(dx))
		else:
			player.velocity.x = move_toward(player.velocity.x, 0.0, (player.config.ground_decel if ground else player.config.air_decel) * delta)
		player.apply_gravity(delta)
		player.move()
		return
	machine.force(&"Idle" if player.is_on_floor() else (&"Jump" if player.velocity.y < 0.0 else &"Fall"), {"keep_velocity": true})
