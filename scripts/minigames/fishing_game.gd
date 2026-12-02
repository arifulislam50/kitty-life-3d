## Mini game 2: Fishing. Cast the line, wait for the bobber to dip, then tap PULL in time.
## You get three casts. Rare fish give more coins; bigger fish can also be used as cat food.
class_name FishingGame
extends Control

signal finished(results: Array)      # Array of {"name", "coins", "item"} (item may be "")

enum Phase { READY, WAIT, BITE, SHOWN, DONE }

const CASTS := 3
const BITE_WINDOW := 1.1

var phase: int = Phase.READY
var casts_left := CASTS
var results: Array = []
var wait_left := 0.0
var bite_left := 0.0
var message := "Tap CAST to throw the line"
var button: Button
var _rng := RandomNumberGenerator.new()
var _shown_time := 0.0
var _t := 0.0


## Which fish do we catch? `r` is a random number 0..1. Rare fish have small ranges.
static func roll_fish(r: float) -> Dictionary:
	if r < 0.45:
		return {"name": "Small Fish", "coins": 15, "item": ""}
	if r < 0.75:
		return {"name": "Silver Fish", "coins": 30, "item": "food_fish"}
	if r < 0.93:
		return {"name": "Golden Fish", "coins": 60, "item": "food_fish"}
	return {"name": "Rainbow Fish", "coins": 120, "item": "food_special"}


func _ready() -> void:
	position = Vector2.ZERO
	size = get_viewport_rect().size
	_rng.randomize()
	button = Button.new()
	button.add_theme_font_size_override("font_size", 40)
	button.custom_minimum_size = Vector2(380, 100)
	button.size = Vector2(380, 100)
	button.pressed.connect(press)
	add_child(button)
	_refresh_button()


func _refresh_button() -> void:
	match phase:
		Phase.READY:
			button.text = "CAST  (%d left)" % casts_left
			button.disabled = false
		Phase.WAIT:
			button.text = "Wait..."
			button.disabled = false
		Phase.BITE:
			button.text = "PULL!!"
			button.disabled = false
		Phase.SHOWN:
			button.text = "..."
			button.disabled = true
		Phase.DONE:
			button.text = "Collect"
			button.disabled = false


## What the button does in each phase. Public so tests can call it.
func press() -> void:
	match phase:
		Phase.READY:
			phase = Phase.WAIT
			wait_left = _rng.randf_range(1.5, 4.0)
			message = "Waiting for a bite..."
		Phase.WAIT:
			_miss("Too early! The fish got scared.")
		Phase.BITE:
			var fish := roll_fish(_rng.randf())
			results.append(fish)
			message = "You caught a %s! +%d coins" % [fish["name"], fish["coins"]]
			_after_cast()
		Phase.DONE:
			finished.emit(results)
	_refresh_button()


func _miss(text: String) -> void:
	message = text
	_after_cast()


func _after_cast() -> void:
	casts_left -= 1
	phase = Phase.SHOWN
	_shown_time = 1.8


## Advances timers. Public so tests can drive it.
func step(delta: float) -> void:
	_t += delta
	match phase:
		Phase.WAIT:
			wait_left -= delta
			if wait_left <= 0.0:
				phase = Phase.BITE
				bite_left = BITE_WINDOW
				message = "A fish is biting! PULL!"
				_refresh_button()
		Phase.BITE:
			bite_left -= delta
			if bite_left <= 0.0:
				_miss("Too slow! It got away.")
				_refresh_button()
		Phase.SHOWN:
			_shown_time -= delta
			if _shown_time <= 0.0:
				if casts_left > 0:
					phase = Phase.READY
					message = "Tap CAST to throw the line"
				else:
					phase = Phase.DONE
					var total := 0
					for r in results:
						total += int(r["coins"])
					message = "All done! You win %d coins." % total
				_refresh_button()


func _process(delta: float) -> void:
	size = get_viewport_rect().size
	button.position = Vector2(size.x * 0.5 - 190.0, size.y - 140.0)
	step(delta)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h * 0.45), Color(0.55, 0.82, 1.0))
	draw_rect(Rect2(0, h * 0.45, w, h * 0.55), Color(0.2, 0.6, 0.9))
	for i in 6:
		var y := h * 0.5 + i * 60.0
		draw_line(Vector2(0, y + sin(_t * 2.0 + i) * 6.0), Vector2(w, y + sin(_t * 2.0 + i + 2.0) * 6.0), Color(1, 1, 1, 0.25), 4.0)
	draw_circle(Vector2(w - 120, 80), 46, Color(1, 0.95, 0.4))
	# dock and rod
	draw_rect(Rect2(0, h * 0.45 - 10, 360, 40), Color(0.62, 0.42, 0.24))
	draw_line(Vector2(200, h * 0.45 - 10), Vector2(480, h * 0.3), Color(0.4, 0.25, 0.1), 8.0)
	var bob := Vector2(w * 0.55, h * 0.62)
	if phase == Phase.BITE:
		bob.y += 26.0 + sin(_t * 30.0) * 8.0
	elif phase == Phase.WAIT:
		bob.y += sin(_t * 3.0) * 4.0
	if phase != Phase.READY and phase != Phase.DONE:
		draw_line(Vector2(480, h * 0.3), bob, Color(1, 1, 1), 2.0)
		draw_circle(bob, 16, Color(1, 0.2, 0.2))
		draw_circle(bob + Vector2(0, -8), 8, Color(1, 1, 1))
		if phase == Phase.BITE:
			draw_string(ThemeDB.fallback_font, bob + Vector2(30, -20), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 80, Color(1, 1, 0.2))
	draw_string(ThemeDB.fallback_font, Vector2(30, 60), "Fishing", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1, 1, 1))
	draw_string(ThemeDB.fallback_font, Vector2(w * 0.5 - 380, h * 0.82), message, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color(1, 1, 1))
