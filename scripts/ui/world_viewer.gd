## Phase 1 test screen: a camera you can drag around, plus buttons that jump to each area of the world.
## It lets you check the whole world on your phone. Later phases replace it with the real game camera and UI.
extends Node

var camera: OrbitCamera
var buttons: Dictionary = {}   # zone name -> Button


func _ready() -> void:
	camera = OrbitCamera.new()
	camera.name = "OrbitCamera"
	add_child(camera)
	camera.make_current()
	camera.focus(WorldBuilder.ZONES["House"], 32.0)
	camera.yaw = 0.5
	_build_ui()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ViewerUI"
	add_child(layer)

	var panel := PanelContainer.new()
	panel.name = "ZonePanel"
	panel.anchor_left = 0.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_top = -120.0
	panel.offset_bottom = 0.0
	layer.add_child(panel)

	var flow := HFlowContainer.new()
	flow.name = "Zones"
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	panel.add_child(flow)

	for zone_name in WorldBuilder.ZONES:
		var b := Button.new()
		b.text = zone_name
		b.custom_minimum_size = Vector2(150, 52)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(_on_zone_pressed.bind(zone_name))
		flow.add_child(b)
		buttons[zone_name] = b

	var title := Label.new()
	title.name = "Title"
	title.text = "%s  -  Phase 1: World Viewer" % GameConfig.GAME_NAME
	title.position = Vector2(16, 10)
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 6)
	layer.add_child(title)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "Drag: look around     Pinch: zoom     Buttons: jump to a place"
	hint.position = Vector2(16, 46)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 5)
	layer.add_child(hint)


func _on_zone_pressed(zone_name: String) -> void:
	var dist := 32.0
	match zone_name:
		"Town": dist = 70.0
		"Forest": dist = 55.0
		"Pond": dist = 38.0
		"River": dist = 60.0
		"Pet Shop", "Food Shop": dist = 22.0
		"Playground": dist = 28.0
	camera.focus(WorldBuilder.ZONES[zone_name], dist)
