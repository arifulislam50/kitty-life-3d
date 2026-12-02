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
		game.hud.close_panel()
		game.state.coins = 750
		game.cat.global_position = Vector3(0, 0.3, 8)
		game.cam.yaw = PI + 0.5
		game.cam.pitch = -0.3
		game.cam.distance = 4.0
	if frame == 40:
		_shot("home")
	if frame == 41:
		game.cat.global_position = Vector3(110, 0.3, -120)
		game.cam.yaw = 0.8
		game.cam.pitch = -0.35
		game.cam.distance = 9.0
	if frame == 80:
		_shot("jungle")
	if frame == 81:
		game.cam.pitch = -1.3
		game.cam.distance = 50.0
	if frame == 110:
		_shot("zoom_far")
	if frame == 111:
		game.cam.distance = 5.0
		game.cam.pitch = -0.4
		game.cat.global_position = game.door_spots["foodshop"] + Vector3(0, 0.3, 0)
		game.cam.yaw = PI / 2.0
	if frame == 140:
		_shot("shop_door")
		game.enter_building("foodshop")
	if frame == 200:
		_shot("inside_shop")
		game.state.growth = 500.0
		game.state.adopt_cat(2)
		game.open_cats()
	if frame == 205:
		_shot("cats_panel")
		return true
	return false


func _shot(n: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, n])
