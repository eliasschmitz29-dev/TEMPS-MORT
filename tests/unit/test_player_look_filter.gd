extends GutTest
## Filtre des mouvements de souris : délai après capture et rejet des sauts impossibles.

var _player: Player


func before_each() -> void:
	_player = (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as Player
	add_child_autofree(_player)


func test_ignored_when_not_captured() -> void:
	assert_false(_player.accept_look_event(Vector2(10, 0), false, 1000))


func test_spurious_jump_right_after_capture_is_ignored() -> void:
	assert_false(_player.accept_look_event(Vector2(0, -900), true, 1000), "premier événement à la capture")
	assert_false(_player.accept_look_event(Vector2(5, 0), true, 1000 + Player.CAPTURE_LOOK_GRACE_MS - 1))


func test_normal_motion_accepted_after_grace() -> void:
	_player.accept_look_event(Vector2.ZERO, true, 1000)
	assert_true(_player.accept_look_event(Vector2(40, -12), true, 1000 + Player.CAPTURE_LOOK_GRACE_MS))


func test_impossible_jump_rejected_even_after_grace() -> void:
	_player.accept_look_event(Vector2.ZERO, true, 1000)
	assert_false(_player.accept_look_event(Vector2(0, 2000), true, 5000))


func test_grace_restarts_on_each_new_capture() -> void:
	_player.accept_look_event(Vector2.ZERO, true, 1000)
	assert_true(_player.accept_look_event(Vector2(10, 0), true, 2000))
	_player.accept_look_event(Vector2.ZERO, false, 3000)
	assert_false(_player.accept_look_event(Vector2(10, 0), true, 3001), "nouvelle capture : nouveau délai")
