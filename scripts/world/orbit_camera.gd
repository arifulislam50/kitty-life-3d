## A camera that circles around a point. Phase 1 uses it to look around the world.
## One finger drag (or mouse drag) turns the camera, two fingers pinch (or mouse wheel) zooms.
## In Phase 3 this is replaced by the third-person follow camera.
class_name OrbitCamera
extends Camera3D

@export var min_distance := 4.0
@export var max_distance := 120.0
@export var rotate_speed := 0.006     # radians per pixel dragged
@export var zoom_speed := 0.02

var target := Vector3(0, 1.5, 0)
var distance := 40.0
var yaw := 0.0
var pitch := -0.55                    # looking a bit downwards

var _goal_target := Vector3(0, 1.5, 0)
var _goal_distance := 40.0
var _touches: Dictionary = {}         # finger index -> position
var _last_pinch := 0.0


func _ready() -> void:
	far = 400.0
	near = 0.2
	_apply()


## Smoothly move the camera to look at `point` from `dist` metres away.
func focus(point: Vector3, dist: float) -> void:
	_goal_target = point + Vector3(0, 1.5, 0)
	_goal_distance = clampf(dist, min_distance, max_distance)


func rotate_by(delta_yaw: float, delta_pitch: float) -> void:
	yaw += delta_yaw
	pitch = clampf(pitch + delta_pitch, -1.35, -0.12)


func zoom_by(amount: float) -> void:
	_goal_distance = clampf(_goal_distance + amount, min_distance, max_distance)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_last_pinch = _pinch_distance()
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			var d := _pinch_distance()
			if _last_pinch > 0.0:
				zoom_by((_last_pinch - d) * zoom_speed * maxf(_goal_distance * 0.1, 1.0))
			_last_pinch = d
		else:
			rotate_by(-event.relative.x * rotate_speed, -event.relative.y * rotate_speed)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		rotate_by(-event.relative.x * rotate_speed, -event.relative.y * rotate_speed)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(-3.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(3.0)


func _pinch_distance() -> float:
	if _touches.size() < 2:
		return 0.0
	var pts: Array = _touches.values()
	return (pts[0] as Vector2).distance_to(pts[1] as Vector2)


func _process(delta: float) -> void:
	var k := 1.0 - exp(-6.0 * delta)
	target = target.lerp(_goal_target, k)
	distance = lerpf(distance, _goal_distance, k)
	_apply()


func _apply() -> void:
	var offset := Vector3(0, 0, distance)
	offset = offset.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)
	global_position = target + offset
	look_at(target, Vector3.UP)
