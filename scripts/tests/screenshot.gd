## Takes screenshots of the running game (needs a display, e.g. xvfb). Usage:
## xvfb-run godot --path . --rendering-driver opengl3 --script res://scripts/tests/screenshot.gd
extends SceneTree

var frame := 0
var game: Node
var shots := 0
var out_dir := "/tmp/shots"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://scenes/main.tscn")
	root.add_child(scene.instantiate())


func _process(_delta: float) -> bool:
	frame += 1
	game = root.get_node("Main/Game")
	if frame == 5:
		game.state.growth = 950.0
		game.state.coins = 500
		game.state.collar = "collar_red"
		game._sync_cat_look()
		game.cat.global_position = Vector3(-3, 0.3, 6)
		game.cam.yaw = PI + 0.7
		game.cam.pitch = -0.2
		game.cam.distance = 3.5
	if frame == 40:
		_shot("cat_adult")
	if frame == 41:
		game.cat.global_position = Vector3(-4.2, 0.3, 4.5)
		game.cam.distance = 8.0
		game.cam.yaw = PI
		game.cam.pitch = -0.5
	if frame == 80:
		_shot("bowls")
		game.open_shop("Food Shop", ["food", "water"])
	if frame == 85:
		_shot("shop")
		game.hud.close_panel()
		game.decor.time_of_day = 0.78
	if frame == 90:
		_shot("sunset")
		game.cat.global_position = Vector3(30, 0.3, 14)
		game.decor.time_of_day = 0.5
		game.cam.yaw = PI + 0.5
	if frame == 125:
		_shot("playground")
		game.start_ball_game()
		game.overlay.get_child(0).step(2.0)
		game.overlay.get_child(0).step(2.0)
	if frame == 130:
		_shot("ball")
		game._close_overlay()
		game.start_fishing()
		game.overlay.get_child(0).press()
	if frame == 135:
		_shot("fishing")
		game._close_overlay()
		game.open_missions()
	if frame == 138:
		_shot("missions")
		return true
	return false


func _shot(n: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, n])
