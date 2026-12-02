## All on-screen UI, built from code: need bars, coins, stage, buttons, toast messages and pop-up panels.
## Buttons work with a finger because Godot turns touches into mouse clicks for Controls.
class_name Hud
extends CanvasLayer

signal action_pressed
signal bag_pressed
signal missions_pressed
signal menu_pressed
signal cats_pressed
signal zoom_pressed(direction: float)
signal plus_pressed
signal side_pressed(key: String)
signal quick_action(name: String)
signal jump_pressed

const BAR_COLORS := {
	"Hunger": Color(1.0, 0.6, 0.15), "Thirst": Color(0.25, 0.65, 1.0),
	"Energy": Color(0.3, 0.85, 0.35), "Happy": Color(1.0, 0.4, 0.7),
}

var bars: Dictionary = {}          # name -> ProgressBar
var coin_label: Label
var stage_label: Label
var hint_label: Label
var toast_label: Label
var action_button: Button
var panel: PanelContainer
var panel_title: Label
var panel_list: VBoxContainer
var panel_open := false
var overlay_open := false          # a mini game covers the screen
var _toast_time := 0.0
var _builder: Callable = Callable()
var _blockers: Array = []          # Controls that should swallow finger input for the 3D world
var _flash := 0.0
var goal_label: Label
var goal_box: PanelContainer
var compass: Control
var compass_label: Label
var growth_bar: ProgressBar
var growth_label: Label
var compass_angle := 0.0
var compass_visible := false
var fade_rect: ColorRect
var portrait: Control
var portrait_color := Color(1.0, 0.58, 0.18)
var minimap: Control
var map_cat := Vector3.ZERO
var map_yaw := 0.0
var map_dots: Array = []
const MAP_RANGE := 70.0


func _ready() -> void:
	layer = 10
	var theme := Theme.new()
	theme.default_font_size = 26
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme
	add_child(root)
	_build_stats(root)
	_build_top(root)
	_build_left_buttons(root)
	_build_right(root)
	_build_bottom(root)
	_build_goal(root)
	_build_zoom_and_fade(root)
	_build_panel(root)


func _style(color: Color, radius: int = 14, border: Color = Color(1, 1, 1, 0.0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(2 if border.a > 0.0 else 0)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func make_button(text: String, color: Color, min_size: Vector2 = Vector2(0, 56)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_stylebox_override("normal", _style(color))
	b.add_theme_stylebox_override("hover", _style(color.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", _style(color.darkened(0.2)))
	b.add_theme_stylebox_override("disabled", _style(Color(0.5, 0.5, 0.55, 0.8)))
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.85, 0.85, 0.9))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	b.add_theme_constant_override("outline_size", 4)
	return b


func round_button(text: String, color: Color, diameter: float, font: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color if st != "pressed" else color.darkened(0.25)
		sb.set_corner_radius_all(int(diameter * 0.5))
		sb.border_color = Color(0.95, 0.75, 0.3)
		sb.set_border_width_all(5)
		sb.shadow_size = 4
		sb.shadow_color = Color(0, 0, 0, 0.35)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_font_size_override("font_size", font)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_outline_color", Color(0.3, 0.15, 0.0))
	b.add_theme_constant_override("outline_size", 6)
	return b


func _place(c: Control, x: float, y: float) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = Vector2(x, y)


func _build_stats(root: Control) -> void:
	# portrait + level + growth bar
	var top := PanelContainer.new()
	top.name = "PortraitBox"
	_place(top, 10, 8)
	top.add_theme_stylebox_override("panel", _style(Color(0.1, 0.1, 0.2, 0.6), 40))
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	top.add_child(h)
	portrait = Control.new()
	portrait.custom_minimum_size = Vector2(78, 78)
	portrait.draw.connect(_draw_portrait)
	h.add_child(portrait)
	var v0 := VBoxContainer.new()
	v0.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v0)
	stage_label = Label.new()
	stage_label.text = "Lv.1"
	stage_label.add_theme_font_size_override("font_size", 28)
	stage_label.add_theme_color_override("font_color", Color(1, 0.95, 0.5))
	v0.add_child(stage_label)
	growth_bar = ProgressBar.new()
	growth_bar.custom_minimum_size = Vector2(210, 22)
	growth_bar.show_percentage = false
	growth_bar.max_value = 100
	growth_bar.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.5), 10))
	growth_bar.add_theme_stylebox_override("fill", _style(Color(1.0, 0.8, 0.15), 10))
	v0.add_child(growth_bar)
	growth_label = Label.new()
	growth_label.add_theme_font_size_override("font_size", 16)
	growth_label.text = "Growth"
	v0.add_child(growth_label)
	# the four need bars with round icons
	var box := VBoxContainer.new()
	box.name = "StatsBox"
	_place(box, 10, 112)
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	for n in ["Hunger", "Thirst", "Energy", "Happy"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		box.add_child(row)
		var icon := Panel.new()
		icon.custom_minimum_size = Vector2(44, 44)
		var isb := StyleBoxFlat.new()
		isb.bg_color = BAR_COLORS[n]
		isb.set_corner_radius_all(22)
		isb.border_color = Color(1, 1, 1)
		isb.set_border_width_all(3)
		icon.add_theme_stylebox_override("panel", isb)
		var il := Label.new()
		il.text = n.substr(0, 1)
		il.set_anchors_preset(Control.PRESET_FULL_RECT)
		il.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		il.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		il.add_theme_font_size_override("font_size", 24)
		icon.add_child(il)
		row.add_child(icon)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		row.add_child(v)
		var l := Label.new()
		l.text = n if n != "Happy" else "Happiness"
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 5)
		v.add_child(l)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(190, 16)
		pb.show_percentage = false
		pb.max_value = 100
		pb.value = 100
		pb.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.55), 8))
		pb.add_theme_stylebox_override("fill", _style(BAR_COLORS[n], 8))
		v.add_child(pb)
		bars[n] = pb


func _draw_portrait() -> void:
	var c := Vector2(39, 39)
	portrait.draw_circle(c, 38, Color(0.95, 0.75, 0.3))
	portrait.draw_circle(c, 33, portrait_color)
	portrait.draw_colored_polygon(PackedVector2Array([Vector2(12, 30), Vector2(16, 6), Vector2(34, 18)]), portrait_color)
	portrait.draw_colored_polygon(PackedVector2Array([Vector2(66, 30), Vector2(62, 6), Vector2(44, 18)]), portrait_color)
	portrait.draw_circle(Vector2(28, 38), 8, Color(1, 1, 1))
	portrait.draw_circle(Vector2(50, 38), 8, Color(1, 1, 1))
	portrait.draw_circle(Vector2(28, 39), 5, Color(0.15, 0.55, 1.0))
	portrait.draw_circle(Vector2(50, 39), 5, Color(0.15, 0.55, 1.0))
	portrait.draw_circle(Vector2(39, 50), 4, Color(1, 0.45, 0.6))


func _build_top(root: Control) -> void:
	var pill := PanelContainer.new()
	pill.name = "CoinPill"
	pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	pill.position = Vector2(-20, 12)
	pill.add_theme_stylebox_override("panel", _style(Color(0.1, 0.1, 0.2, 0.7), 30))
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pill)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	pill.add_child(h)
	var coin := Control.new()
	coin.custom_minimum_size = Vector2(44, 44)
	coin.draw.connect(func():
		coin.draw_circle(Vector2(22, 22), 21, Color(0.85, 0.55, 0.0))
		coin.draw_circle(Vector2(22, 22), 17, Color(1.0, 0.85, 0.2))
		coin.draw_circle(Vector2(22, 22), 9, Color(1.0, 0.95, 0.5)))
	h.add_child(coin)
	coin_label = Label.new()
	coin_label.text = "0"
	coin_label.custom_minimum_size = Vector2(90, 0)
	coin_label.add_theme_font_size_override("font_size", 32)
	h.add_child(coin_label)
	var plus := round_button("+", Color(0.2, 0.75, 0.3), 46, 32)
	plus.pressed.connect(func(): plus_pressed.emit())
	h.add_child(plus)
	_blockers.append(plus)


func _build_left_buttons(root: Control) -> void:
	var defs := [["Shop", Color(0.9, 0.3, 0.35), "shop"], ["Daily\nGift", Color(0.7, 0.35, 0.9), "daily"], ["Tasks", Color(0.25, 0.7, 0.45), "tasks"]]
	var y := 330.0
	for d in defs:
		var b := round_button(d[0], d[1], 80, 19)
		_place(b, 12, y)
		var key: String = d[2]
		b.pressed.connect(func(): side_pressed.emit(key))
		root.add_child(b)
		_blockers.append(b)
		y += 92.0


func _build_right(root: Control) -> void:
	minimap = Control.new()
	minimap.name = "Minimap"
	minimap.custom_minimum_size = Vector2(200, 200)
	minimap.size = Vector2(200, 200)
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.position = Vector2(-212, 10)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(_draw_minimap)
	root.add_child(minimap)
	var defs := [["Cats", Color(1.0, 0.55, 0.3), "cats"], ["Bag", Color(0.35, 0.55, 0.95), "bag"], ["Menu", Color(0.6, 0.45, 0.85), "menu"]]
	var y := 380.0
	for d in defs:
		var b := round_button(d[0], d[1], 62, 17)
		b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		b.position = Vector2(-80, y)
		var key: String = d[2]
		b.pressed.connect(func(): side_pressed.emit(key))
		root.add_child(b)
		_blockers.append(b)
		y += 70.0


func _build_bottom(root: Control) -> void:
	var defs := [["Feed", Color(0.95, 0.5, 0.15)], ["Water", Color(0.25, 0.6, 1.0)], ["Play", Color(0.75, 0.3, 0.9)], ["Sleep", Color(0.35, 0.4, 0.9)], ["Bath", Color(0.3, 0.8, 0.85)]]
	var x := 640.0 - (5 * 92.0 + 4 * 12.0) * 0.5
	for d in defs:
		var b := round_button(d[0], d[1], 92, 22)
		_place(b, x, 612)
		var key: String = String(d[0]).to_lower()
		b.pressed.connect(func(): quick_action.emit(key))
		root.add_child(b)
		_blockers.append(b)
		x += 104.0
	var jump := round_button("Jump", Color(0.35, 0.35, 0.45), 110, 24)
	jump.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump.position = Vector2(-140, -135)
	jump.pressed.connect(func(): jump_pressed.emit())
	root.add_child(jump)
	_blockers.append(jump)

	action_button = make_button("Action", Color(1.0, 0.45, 0.2), Vector2(320, 84))
	action_button.name = "ActionButton"
	action_button.add_theme_font_size_override("font_size", 32)
	action_button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action_button.grow_horizontal = Control.GROW_DIRECTION_BOTH
	action_button.position = Vector2(0, -205)
	action_button.visible = false
	action_button.pressed.connect(func(): action_pressed.emit())
	root.add_child(action_button)
	_blockers.append(action_button)

	toast_label = Label.new()
	toast_label.name = "Toast"
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_label.position = Vector2(0, -250)
	toast_label.add_theme_font_size_override("font_size", 30)
	toast_label.add_theme_color_override("font_color", Color(1, 1, 1))
	toast_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	toast_label.add_theme_constant_override("outline_size", 10)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_label)

	hint_label = Label.new()
	hint_label.name = "Hint"
	hint_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint_label.position = Vector2(0, 150)
	hint_label.add_theme_font_size_override("font_size", 28)
	hint_label.add_theme_color_override("font_color", Color(1, 0.95, 0.4))
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	hint_label.add_theme_constant_override("outline_size", 8)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_label)


## Map data from the game: the cat position, camera yaw and coloured dots to show.
func set_minimap(cat_pos: Vector3, yaw: float, dots: Array) -> void:
	map_cat = cat_pos
	map_yaw = yaw
	map_dots = dots
	minimap.queue_redraw()


func _map_point(p: Vector3) -> Vector2:
	var rel := p - map_cat
	var right := Vector3(cos(map_yaw), 0, -sin(map_yaw))
	var fwd := Vector3(-sin(map_yaw), 0, -cos(map_yaw))
	return Vector2(100, 100) + Vector2(rel.dot(right), -rel.dot(fwd)) * (92.0 / MAP_RANGE)


func _draw_minimap() -> void:
	var c := Vector2(100, 100)
	minimap.draw_circle(c, 98, Color(0.95, 0.75, 0.3))
	minimap.draw_circle(c, 92, Color(0.3, 0.72, 0.3))
	# roads (main road and the town avenue) and the pond, drawn as dots so nothing leaves the circle
	var dot_r := 4.0 * 92.0 / MAP_RANGE
	for r in [[Vector3(-300, 0, 30), Vector3(300, 0, 30)], [Vector3(0, 0, 30), Vector3(0, 0, 90)]]:
		var a_p: Vector3 = r[0]
		var b_p: Vector3 = r[1]
		var steps := int(a_p.distance_to(b_p) / 3.0)
		for i in range(steps + 1):
			var pt := _map_point(a_p.lerp(b_p, float(i) / maxf(steps, 1)))
			if pt.distance_to(c) < 90.0:
				minimap.draw_circle(pt, dot_r, Color(0.45, 0.45, 0.5))
	var pond := _map_point(Vector3(-50, 0, -10))
	if pond.distance_to(c) < 80.0:
		minimap.draw_circle(pond, 11.0, Color(0.3, 0.6, 1.0))
	for d in map_dots:
		var pt := _map_point(d["pos"])
		if pt.distance_to(c) < 88.0:
			minimap.draw_circle(pt, d.get("r", 4.0), d["color"])
	# the cat: an arrow that always points up (the map turns with the camera)
	minimap.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 9), c + Vector2(0, 4), c + Vector2(-8, 9)]), Color(1.0, 0.55, 0.1))
	minimap.draw_arc(c, 92, 0, TAU, 40, Color(1, 1, 1, 0.8), 2.0)
	minimap.draw_string(ThemeDB.fallback_font, Vector2(94, 20), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))


func _build_goal(root: Control) -> void:
	goal_box = PanelContainer.new()
	goal_box.name = "GoalBox"
	goal_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	goal_box.position = Vector2(-324, 218)
	goal_box.custom_minimum_size = Vector2(312, 0)
	goal_box.size = Vector2(312, 100)
	goal_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_box.add_theme_stylebox_override("panel", _style(Color(0.08, 0.1, 0.2, 0.78), 16, Color(1, 0.85, 0.3)))
	root.add_child(goal_box)
	var v := VBoxContainer.new()
	goal_box.add_child(v)
	var t := Label.new()
	t.text = "! Main Quest"
	t.add_theme_font_size_override("font_size", 24)
	t.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	v.add_child(t)
	goal_label = Label.new()
	goal_label.add_theme_font_size_override("font_size", 21)
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.custom_minimum_size = Vector2(290, 0)
	v.add_child(goal_label)
	compass = Control.new()
	compass.name = "Compass"
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.position = Vector2(-45, 80)
	compass.custom_minimum_size = Vector2(90, 90)
	compass.size = Vector2(90, 90)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compass.draw.connect(_draw_compass)
	root.add_child(compass)
	compass_label = Label.new()
	compass_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	compass_label.position = Vector2(0, 174)
	compass_label.add_theme_font_size_override("font_size", 24)
	compass_label.add_theme_color_override("font_color", Color(1, 1, 1))
	compass_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	compass_label.add_theme_constant_override("outline_size", 8)
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(compass_label)


func _draw_compass() -> void:
	if not compass_visible:
		return
	var c := Vector2(45, 45)
	compass.draw_circle(c, 42, Color(0, 0, 0, 0.45))
	compass.draw_arc(c, 42, 0, TAU, 32, Color(1, 0.9, 0.3), 3.0)
	var a := compass_angle
	var tip := c + Vector2(sin(a), -cos(a)) * 34
	var l := c + Vector2(sin(a + 2.5), -cos(a + 2.5)) * 22
	var r := c + Vector2(sin(a - 2.5), -cos(a - 2.5)) * 22
	compass.draw_colored_polygon(PackedVector2Array([tip, l, c, r]), Color(1.0, 0.85, 0.1))


func _build_zoom_and_fade(root: Control) -> void:
	for k in 2:
		var b := make_button("+" if k == 0 else "-", Color(0.2, 0.2, 0.35, 0.85), Vector2(70, 70))
		b.add_theme_font_size_override("font_size", 40)
		b.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b.position = Vector2(905 + k * 80, 622)
		b.custom_minimum_size = Vector2(70, 70)
		b.size = Vector2(70, 70)
		var dir := -1.0 if k == 0 else 1.0
		b.pressed.connect(func(): zoom_pressed.emit(dir))
		root.add_child(b)
		_blockers.append(b)
	fade_rect = ColorRect.new()
	fade_rect.name = "Fade"
	fade_rect.color = Color(0, 0, 0, 1)
	fade_rect.modulate.a = 0.0
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)


## Fades to black, runs `middle` (e.g. teleport into a house), then fades back.
func fade(middle: Callable) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "modulate:a", 1.0, 0.22)
	tw.tween_callback(middle)
	tw.tween_property(fade_rect, "modulate:a", 0.0, 0.3)


## Shows the big goal text at the top. Empty text hides the banner.
func set_goal(text: String) -> void:
	goal_label.text = text
	goal_box.visible = text != ""


## Points the compass arrow. `angle` 0 = straight ahead, positive = to the right. `show_it` false hides it.
func set_compass(show_it: bool, angle: float = 0.0, text: String = "") -> void:
	compass_visible = show_it and not panel_open and not overlay_open
	compass_angle = angle
	compass_label.text = text if compass_visible else ""
	compass.queue_redraw()


func _build_panel(root: Control) -> void:
	panel = PanelContainer.new()
	panel.name = "Panel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 520)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override("panel", _style(Color(0.98, 0.95, 0.88, 0.99), 24, Color(0.55, 0.35, 0.2)))
	panel.visible = false
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	panel_title = Label.new()
	panel_title.add_theme_font_size_override("font_size", 36)
	panel_title.add_theme_color_override("font_color", Color(0.45, 0.25, 0.1))
	panel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(panel_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 340)
	v.add_child(scroll)
	panel_list = VBoxContainer.new()
	panel_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_list.add_theme_constant_override("separation", 8)
	scroll.add_child(panel_list)
	var close := make_button("Close", Color(0.85, 0.3, 0.3), Vector2(0, 60))
	close.pressed.connect(close_panel)
	v.add_child(close)


# ---------------------------------------------------------------- public API
func update_from(state: GameState) -> void:
	(bars["Hunger"] as ProgressBar).value = state.hunger
	(bars["Thirst"] as ProgressBar).value = state.thirst
	(bars["Energy"] as ProgressBar).value = state.energy
	(bars["Happy"] as ProgressBar).value = state.happiness
	coin_label.text = "%d" % state.coins
	growth_bar.value = state.stage_progress() * 100.0
	stage_label.text = "Lv.%d  %s" % [1 + int(state.growth / 60.0), state.stage_name()]
	growth_label.text = "%s  -  %s" % [state.cat_name, "ready to sell!" if state.stage() >= 3 else "growing"]
	var col: Color = GameConfig.COAT_COLORS[state.coat]
	if col != portrait_color:
		portrait_color = col
		portrait.queue_redraw()


func toast(text: String, seconds: float = 2.5) -> void:
	toast_label.text = text
	_toast_time = seconds


func set_hint(text: String) -> void:
	hint_label.text = text


func set_action(label: String) -> void:
	action_button.visible = label != "" and not panel_open and not overlay_open
	action_button.text = label


## True if a finger at `pos` is on the UI (so the 3D world should ignore it).
func blocks_point(pos: Vector2) -> bool:
	if panel_open or overlay_open:
		return true
	for b in _blockers:
		var c: Control = b
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


## Opens the pop-up. `builder` returns an Array of rows:
## {"text": String, "button": String (optional), "cb": Callable, "disabled": bool, "color": Color}.
func open_panel(title: String, builder: Callable) -> void:
	_builder = builder
	panel_title.text = title
	panel_open = true
	panel.visible = true
	action_button.visible = false
	_render()


func refresh_panel() -> void:
	if panel_open:
		_render()


func close_panel() -> void:
	panel_open = false
	panel.visible = false
	_builder = Callable()


func _render() -> void:
	for c in panel_list.get_children():
		c.queue_free()
	if not _builder.is_valid():
		return
	var rows: Array = _builder.call()
	for r in rows:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		panel_list.add_child(row)
		var l := Label.new()
		l.text = r["text"]
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_color_override("font_color", r.get("text_color", Color(0.25, 0.15, 0.1)))
		l.add_theme_font_size_override("font_size", r.get("font_size", 26))
		row.add_child(l)
		if r.has("button"):
			var b := make_button(r["button"], r.get("color", Color(0.25, 0.7, 0.4)), Vector2(190, 56))
			b.disabled = r.get("disabled", false)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var cb: Callable = r["cb"]
			b.pressed.connect(func():
				cb.call()
				if panel_open and _builder.is_valid():
					_render())
			row.add_child(b)


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		toast_label.modulate.a = clampf(_toast_time / 0.5, 0.0, 1.0)
		if _toast_time <= 0.0:
			toast_label.text = ""
	_flash += delta * 5.0
	# a bar flashes when the need is low
	for n in bars:
		var pb: ProgressBar = bars[n]
		pb.modulate = Color(1, 0.5, 0.5) if pb.value < 25.0 and sin(_flash) > 0.0 else Color(1, 1, 1)
