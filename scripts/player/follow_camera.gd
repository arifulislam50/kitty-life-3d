## Third-person camera that follows the cat. Swipe to rotate, pinch to zoom.
class_name FollowCamera
extends Node3D

const MIN_DISTANCE := 1.3
const MAX_DISTANCE := 60.0

var camera: Camera3D
var target: Node3D
var yaw := 0.0
var pitch := -0.45          # radians, negative = looking down
var distance := 7.0
var height_offset := 1.0


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 65.0
	camera.near = 0.1
	camera.far = 500.0
	add_child(camera)
	camera.current = true
	_apply()


func rotate_by(dx: float, dy: float) -> void:
	yaw -= dx
	pitch = clampf(pitch - dy, -1.5, 0.15)


func zoom_by(amount: float) -> void:
	distance = clampf(distance * exp(amount * 0.12), MIN_DISTANCE, MAX_DISTANCE)


func _process(delta: float) -> void:
	if target:
		var want := target.global_position + Vector3(0, height_offset, 0)
		global_position = global_position.lerp(want, clampf(delta * 8.0, 0.0, 1.0))
	_apply()


func _apply() -> void:
	rotation = Vector3(pitch, yaw, 0)
	if camera:
		camera.position = Vector3(0, 0, _free_distance())


## Pulls the camera closer if a wall or tree is between it and the cat.
func _free_distance() -> float:
	if not is_inside_tree() or get_world_3d() == null:
		return distance
	var from := global_position
	var to := global_position + global_transform.basis.z * distance
	var q := PhysicsRayQueryParameters3D.create(from, to)
	if target is CollisionObject3D:
		q.exclude = [(target as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return distance
	return maxf(1.5, from.distance_to(hit["position"]) - 0.3)


## Direction on the ground that is "up the screen" for the current camera yaw.
func forward_flat() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))


func right_flat() -> Vector3:
	return Vector3(cos(yaw), 0, -sin(yaw))
