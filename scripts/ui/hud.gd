## All on-screen UI, built from code: need bars, coins, stage, buttons, toast messages and pop-up panels.
## Buttons work with a finger because Godot turns touches into mouse clicks for Controls.
class_name Hud
extends CanvasLayer

signal action_pressed
signal bag_pressed
signal missions_pressed
signal menu_pressed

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
	_build_top_right(root)
	_build_bottom(root)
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


func _build_stats(root: Control) -> void:
	var box := PanelContainer.new()
	box.name = "StatsBox"
	box.position = Vector2(12, 10)
	box.add_theme_stylebox_override("panel", _style(Color(0.1, 0.1, 0.2, 0.55), 16))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	box.add_child(v)
	stage_label = Label.new()
	stage_label.text = "Baby Cat"
	stage_label.add_theme_font_size_override("font_size", 24)
	stage_label.add_theme_color_override("font_color", Color(1, 0.95, 0.6))
	v.add_child(stage_label)
	for n in ["Hunger", "Thirst", "Energy", "Happy"]:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		v.add_child(h)
		var l := Label.new()
		l.text = n
		l.custom_minimum_size = Vector2(92, 0)
		l.add_theme_font_size_override("font_size", 20)
		h.add_child(l)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(190, 20)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.show_percentage = false
		pb.min_value = 0
		pb.max_value = 100
		pb.value = 100
		pb.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.5), 8))
		pb.add_theme_stylebox_override("fill", _style(BAR_COLORS[n], 8))
		h.add_child(pb)
		bars[n] = pb


func _build_top_right(root: Control) -> void:
	var box := HBoxContainer.new()
	box.name = "TopRight"
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.position = Vector2(-12, 10)
	box.add_theme_constant_override("separation", 10)
	root.add_child(box)
	var coin_panel := PanelContainer.new()
	coin_panel.add_theme_stylebox_override("panel", _style(Color(1.0, 0.8, 0.15, 0.95), 20, Color(0.7, 0.45, 0.0)))
	coin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(coin_panel)
	coin_label = Label.new()
	coin_label.text = "Coins 0"
	coin_label.add_theme_color_override("font_color", Color(0.35, 0.2, 0.0))
	coin_panel.add_child(coin_label)
	var bag := make_button("Bag", Color(0.35, 0.55, 0.95), Vector2(90, 56))
	var mis := make_button("Tasks", Color(0.3, 0.75, 0.45), Vector2(100, 56))
	var menu := make_button("Menu", Color(0.6, 0.45, 0.85), Vector2(100, 56))
	box.add_child(bag)
	box.add_child(mis)
	box.add_child(menu)
	bag.pressed.connect(func(): bag_pressed.emit())
	mis.pressed.connect(func(): missions_pressed.emit())
	menu.pressed.connect(func(): menu_pressed.emit())
	_blockers.append_array([bag, mis, menu])


func _build_bottom(root: Control) -> void:
	action_button = make_button("Action", Color(1.0, 0.45, 0.2), Vector2(260, 90))
	action_button.name = "ActionButton"
	action_button.add_theme_font_size_override("font_size", 34)
	action_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	action_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	action_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action_button.position = Vector2(-30, -30)
	action_button.visible = false
	action_button.pressed.connect(func(): action_pressed.emit())
	root.add_child(action_button)
	_blockers.append(action_button)

	toast_label = Label.new()
	toast_label.name = "Toast"
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_label.position = Vector2(0, -120)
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
	hint_label.position = Vector2(0, 80)
	hint_label.add_theme_font_size_override("font_size", 28)
	hint_label.add_theme_color_override("font_color", Color(1, 0.95, 0.4))
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	hint_label.add_theme_constant_override("outline_size", 8)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint_label)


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
	coin_label.text = "Coins %d" % state.coins
	stage_label.text = "%s  -  %s" % [state.cat_name, state.stage_name()]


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
