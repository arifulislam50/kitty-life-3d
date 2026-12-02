## The playable cat: a physics body that walks/runs where the player points, with a CatModel inside.
class_name Cat
extends CharacterBody3D

const WALK_SPEED := 4.0
const RUN_SPEED := 9.0
const GRAVITY := 25.0

var model: CatModel
var move_world := Vector3.ZERO      # wanted direction in world space (length 0..1), set by Game
var wants_run := false
var busy_until := 0.0               # while > now the cat plays an action animation and does not move
var busy_activity: int = CatModel.Activity.IDLE
var face_point := Vector3.ZERO
var _now := 0.0
var is_running := false
var is_moving := false
var is_sleeping := false
var _jump_pending := false


func setup(coat: Color) -> void:
	name = "Cat"
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.0
	shape.shape = cap
	shape.position.y = 0.5
	add_child(shape)
	model = CatModel.new()
	model.name = "Model"
	add_child(model)
	model.build(coat)


func apply_stage(stage: int) -> void:
	var s: float = GameConfig.STAGE_SCALES[clampi(stage, 0, 3)]
	model.scale = Vector3.ONE * s
	var cap := (get_child(0) as CollisionShape3D).shape as CapsuleShape3D
	cap.radius = 0.4 * s
	cap.height = maxf(1.0 * s, cap.radius * 2.0 + 0.05)
	(get_child(0) as CollisionShape3D).position.y = cap.height * 0.5


## Play an action animation (eating, sleeping ...) for `seconds`; the cat stands still meanwhile.
func do_action(activity: int, seconds: float, look_at_point: Vector3 = Vector3.ZERO) -> void:
	busy_activity = activity
	busy_until = _now + seconds
	is_sleeping = activity == CatModel.Activity.SLEEP
	if look_at_point != Vector3.ZERO:
		var d := look_at_point - global_position
		d.y = 0
		if d.length() > 0.05:
			rotation.y = atan2(d.x, d.z)


func is_busy() -> bool:
	return _now < busy_until


func stop_action() -> void:
	busy_until = 0.0
	is_sleeping = false


func _physics_process(delta: float) -> void:
	_now += delta
	var busy := is_busy()
	if not busy and is_sleeping:
		is_sleeping = false
	var dir := move_world if not busy else Vector3.ZERO
	var speed := RUN_SPEED if wants_run else WALK_SPEED
	var target := dir * speed * minf(dir.length(), 1.0) if dir.length() > 0.01 else Vector3.ZERO
	var horizontal := Vector3(velocity.x, 0, velocity.z).lerp(target, clampf(delta * 10.0, 0.0, 1.0))
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if _jump_pending:
		velocity.y = 7.5
		_jump_pending = false
	elif is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if global_position.y < -5.0:    # safety net: never fall out of the world
		global_position = Vector3(0, 1.0, 10)
		velocity = Vector3.ZERO
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	is_moving = flat_speed > 0.4
	is_running = is_moving and wants_run and flat_speed > WALK_SPEED * 1.2
	if is_moving and dir.length() > 0.01:
		var want_yaw := atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, want_yaw, clampf(delta * 12.0, 0.0, 1.0))
	var activity: int = CatModel.Activity.IDLE
	if busy:
		activity = busy_activity
	elif is_running:
		activity = CatModel.Activity.RUN
	elif is_moving:
		activity = CatModel.Activity.WALK
	model.set_activity(activity)
	model.animate(delta)


## Builds a fresh model (used when a new cat with a different coat colour arrives).
func rebuild(coat: Color) -> void:
	if model:
		model.queue_free()
	model = CatModel.new()
	model.name = "Model"
	add_child(model)
	model.build(coat)


func jump() -> void:
	if is_on_floor() and not is_busy():
		_jump_pending = true
