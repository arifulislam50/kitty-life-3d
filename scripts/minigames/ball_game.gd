## Mini game 1: Ball Catching. Slide your finger left/right to move the cat basket and catch
## falling balls. Gold stars are worth 3, rotten fish take 2 points away. 30 seconds.
class_name BallGame
extends Control

signal finished(score: int, caught: int)

const DURATION := 30.0
const BALL_COLORS := [Color(1, 0.3, 0.4), Color(1, 0.8, 0.2), Color(0.3, 0.7, 1.0), Color(0.5, 0.9, 0.4), Color(0.8, 0.5, 1.0)]

var time_left := DURATION
var score := 0
var caught := 0
var basket_x := 640.0
var items: Array = []        # {pos: Vector2, vy: float, kind: String, color: Color}
var running := true
var _spawn := 0.5
var _rng := RandomNumberGenerator.new()
var _result_box: VBoxContainer


static func coins_for(final_score: int) -> int:
	return maxi(0, final_score) * 3


func _ready() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	mouse_filter = Control.MOUSE_FILTER_STOP
	_rng.randomize()
	basket_x = size.x * 0.5 if size.x > 0 else 640.0
	mouse_filter = Control.MOUSE_FILTER_STOP


## Moves the basket and checks catches. Public so tests can drive it without a screen.
func step(delta: float, width: float = 1280.0, height: float = 720.0) -> void:
	if not running:
		return
	time_left -= delta
	_spawn -= delta
	if _spawn <= 0.0:
		_spawn = lerpf(0.65, 0.35, 1.0 - time_left / DURATION)
		var r := _rng.randf()
		var kind := "ball"
		var col: Color = BALL_COLORS[_rng.randi() % BALL_COLORS.size()]
		if r > 0.92:
			kind = "star"
			col = Color(1, 0.9, 0.1)
		elif r < 0.12:
			kind = "bad"
			col = Color(0.45, 0.5, 0.35)
		items.append({"pos": Vector2(_rng.randf_range(60, width - 60), -30.0), "vy": _rng.randf_range(220, 340), "kind": kind, "color": col})
	var keep: Array = []
	var basket_y := height - 110.0
	for it in items:
		it["pos"].y += float(it["vy"]) * delta
		var p: Vector2 = it["pos"]
		if absf(p.x - basket_x) < 70.0 and absf(p.y - basket_y) < 40.0:
			match it["kind"]:
				"ball":
					score += 1
					caught += 1
				"star":
					score += 3
					caught += 1
				"bad":
					score = maxi(0, score - 2)
			continue
		if p.y < height + 40.0:
			keep.append(it)
	items = keep
	if time_left <= 0.0:
		time_left = 0.0
		running = false
		_show_result()


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	step(delta, size.x, size.y)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		basket_x = clampf((event as InputEventMouseMotion).position.x, 70.0, size.x - 70.0)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		basket_x = clampf((event as InputEventMouseButton).position.x, 70.0, size.x - 70.0)


func _show_result() -> void:
	_result_box = VBoxContainer.new()
	_result_box.set_anchors_preset(Control.PRESET_CENTER)
	_result_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result_box.add_theme_constant_override("separation", 14)
	add_child(_result_box)
	var l := Label.new()
	l.text = "Time's up!\nScore: %d\nYou win %d coins!" % [score, coins_for(score)]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 44)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 10)
	_result_box.add_child(l)
	var b := Button.new()
	b.text = "Collect coins"
	b.custom_minimum_size = Vector2(300, 80)
	b.add_theme_font_size_override("font_size", 34)
	b.pressed.connect(func(): finished.emit(score, caught))
	_result_box.add_child(b)


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.45, 0.75, 1.0))
	draw_rect(Rect2(0, h * 0.55, w, h * 0.45), Color(0.45, 0.85, 0.4))
	draw_circle(Vector2(w - 120, 90), 50, Color(1, 0.95, 0.4))
	for it in items:
		var p: Vector2 = it["pos"]
		match it["kind"]:
			"star":
				draw_circle(p, 26, Color(1, 0.9, 0.1))
				draw_circle(p, 16, Color(1, 1, 0.6))
			"bad":
				draw_colored_polygon(PackedVector2Array([p + Vector2(-30, 0), p + Vector2(0, -16), p + Vector2(30, 0), p + Vector2(0, 16)]), Color(0.45, 0.5, 0.35))
				draw_colored_polygon(PackedVector2Array([p + Vector2(30, 0), p + Vector2(48, -14), p + Vector2(48, 14)]), Color(0.45, 0.5, 0.35))
			_:
				draw_circle(p, 22, it["color"])
				draw_circle(p + Vector2(-7, -7), 6, Color(1, 1, 1, 0.7))
	# cat basket
	var by := h - 110.0
	draw_circle(Vector2(basket_x, by + 10), 56, Color(1.0, 0.6, 0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(basket_x - 52, by - 20), Vector2(basket_x - 40, by - 70), Vector2(basket_x - 10, by - 36)]), Color(1.0, 0.6, 0.2))
	draw_colored_polygon(PackedVector2Array([Vector2(basket_x + 52, by - 20), Vector2(basket_x + 40, by - 70), Vector2(basket_x + 10, by - 36)]), Color(1.0, 0.6, 0.2))
	draw_circle(Vector2(basket_x - 20, by), 8, Color(1, 1, 1))
	draw_circle(Vector2(basket_x + 20, by), 8, Color(1, 1, 1))
	draw_circle(Vector2(basket_x - 20, by), 4, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(basket_x + 20, by), 4, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(basket_x, by + 14), 6, Color(1, 0.5, 0.6))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(24, 50), "Score: %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1))
	draw_string(font, Vector2(w * 0.5 - 60, 50), "Time: %d" % int(ceil(time_left)), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 0.6))
	if time_left > DURATION - 3.0:
		draw_string(font, Vector2(w * 0.5 - 330, h * 0.35), "Slide your finger to catch the balls!", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1))
