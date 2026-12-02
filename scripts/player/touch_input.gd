## Reads finger input. No visible joystick:
##  - left side of the screen: drag to walk (drag far / fast = run)
##  - right side: swipe to rotate the camera, tap to interact
##  - two fingers on the right side: pinch to zoom
## On a computer it also works with the mouse (left drag = walk, right drag = camera, wheel = zoom).
class_name TouchInput
extends Node

signal tapped(position: Vector2)
signal camera_rotated(dx: float, dy: float)
signal zoomed(amount: float)

const DEAD_ZONE := 22.0
const FULL_STRENGTH := 110.0
const RUN_DISTANCE := 150.0
const RUN_SPEED_PX := 1800.0
const MOVE_ZONE_FRACTION := 0.55
const TAP_MAX_TIME := 0.3
const TAP_MAX_MOVE := 22.0

var move_vector := Vector2.ZERO      # x: right, y: down on screen (up = forward = negative y)
var running := false
var blocker: Callable = Callable()   # func(pos: Vector2) -> bool, true if the HUD owns that point
var enabled := true

var _touches: Dictionary = {}        # id -> {zone, start, pos, t0, moved, origin}
var _pinch_last := 0.0
var _move_id := -1
var _speed_smooth := 0.0
var _use_mouse := false


func _ready() -> void:
	_use_mouse = not DisplayServer.is_touchscreen_available()


func _screen_size() -> Vector2:
	return get_viewport().get_visible_rect().size


func _zone_for(pos: Vector2) -> String:
	return "move" if pos.x < _screen_size().x * MOVE_ZONE_FRACTION else "camera"


func reset() -> void:
	_touches.clear()
	_move_id = -1
	move_vector = Vector2.ZERO
	running = false


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			_begin(e.index, e.position)
		else:
			_end(e.index, e.position)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_drag(d.index, d.position, d.relative)
	elif _use_mouse:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				zoomed.emit(-1.0)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				zoomed.emit(1.0)
			elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
				var id := 100 + mb.button_index
				if mb.pressed:
					_begin(id, mb.position, "move" if mb.button_index == MOUSE_BUTTON_LEFT else "camera")
				else:
					_end(id, mb.position)
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			for id in _touches.keys():
				if id >= 100:
					_drag(id, mm.position, mm.relative)


func _begin(id: int, pos: Vector2, force_zone: String = "") -> void:
	if blocker.is_valid() and blocker.call(pos):
		return
	var zone := force_zone if force_zone != "" else _zone_for(pos)
	_touches[id] = {"zone": zone, "start": pos, "pos": pos, "t0": Time.get_ticks_msec() / 1000.0, "moved": 0.0, "origin": pos}
	if zone == "move" and _move_id == -1:
		_move_id = id
	_pinch_last = _pinch_distance()


func _end(id: int, pos: Vector2) -> void:
	if not _touches.has(id):
		return
	var t: Dictionary = _touches[id]
	var held := Time.get_ticks_msec() / 1000.0 - float(t["t0"])
	if t["zone"] == "camera" and held <= TAP_MAX_TIME and float(t["moved"]) <= TAP_MAX_MOVE and _camera_touch_count() == 1:
		tapped.emit(pos)
	_touches.erase(id)
	if id == _move_id:
		_move_id = -1
		move_vector = Vector2.ZERO
		running = false
		_speed_smooth = 0.0
	_pinch_last = 0.0


func _drag(id: int, pos: Vector2, relative: Vector2) -> void:
	if not _touches.has(id):
		return
	var t: Dictionary = _touches[id]
	t["pos"] = pos
	t["moved"] = float(t["moved"]) + relative.length()
	if t["zone"] == "move":
		if id != _move_id:
			return
		var origin: Vector2 = t["origin"]
		var v := pos - origin
		if v.length() > RUN_DISTANCE + 60.0:        # floating origin: follows the finger
			origin = pos - v.normalized() * (RUN_DISTANCE + 60.0)
			t["origin"] = origin
			v = pos - origin
		var dist := v.length()
		_speed_smooth = lerpf(_speed_smooth, relative.length() * 60.0, 0.2)
		if dist < DEAD_ZONE:
			move_vector = Vector2.ZERO
			running = false
		else:
			var strength := clampf((dist - DEAD_ZONE) / (FULL_STRENGTH - DEAD_ZONE), 0.0, 1.0)
			move_vector = v.normalized() * maxf(strength, 0.35)
			running = dist > RUN_DISTANCE or _speed_smooth > RUN_SPEED_PX
	else:
		if _camera_touch_count() >= 2:
			var d := _pinch_distance()
			if _pinch_last > 0.0:
				zoomed.emit((_pinch_last - d) * 0.03)
			_pinch_last = d
		else:
			camera_rotated.emit(relative.x * 0.006, relative.y * 0.004)


func _camera_touch_count() -> int:
	var n := 0
	for id in _touches:
		if _touches[id]["zone"] == "camera":
			n += 1
	return n


func _pinch_distance() -> float:
	var pts: Array = []
	for id in _touches:
		if _touches[id]["zone"] == "camera":
			pts.append(_touches[id]["pos"])
	if pts.size() >= 2:
		return (pts[0] as Vector2).distance_to(pts[1])
	return 0.0
